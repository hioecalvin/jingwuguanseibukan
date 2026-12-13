import { randomUUID } from "node:crypto";
import { NextResponse } from "next/server";
import { configuredApplicationOrigin } from "@/lib/application-origin";
import { normalizeWallpaper, readWallpaperBody } from "@/lib/wallpaper-image";
import { consumeDurableRateLimit } from "@/lib/security/durable-rate-limit";
import { createClient } from "@/lib/supabase/server";
import { createAdminClient } from "@/lib/supabase/admin";

export const runtime = "nodejs";
const headers = { "Cache-Control": "private, no-store", Vary: "Cookie", "Cross-Origin-Resource-Policy": "same-origin", "X-Content-Type-Options": "nosniff" };
const reply = (error: string, status: number) => NextResponse.json({ error }, { status, headers });
const objectPattern = /^[0-9a-f-]{36}\/[0-9a-f-]{36}\.jpg$/;

const enabled = () => process.env.NEXT_PUBLIC_MEMBER_WALLS_ENABLED === "true";

/** Fetch bytes only after the caller-bound member visibility check. No public/signed URLs. */
export async function GET(request: Request) {
  if (!enabled()) return reply("Not available.", 404);
  try {
    const member = new URL(request.url).searchParams.get("member");
    if (!member || member.length > 40) return reply("Wallpaper unavailable.", 404);
    const client = await createClient();
    const { data: { user }, error } = await client.auth.getUser();
    if (error || !user) return reply("Please sign in again.", 401);
    const result = await client.rpc("get_member_wallpaper", { target_js_id: member });
    const path = result.data?.object_path;
    if (result.error || typeof path !== "string" || !objectPattern.test(path)) return reply("Wallpaper unavailable.", 404);
    const file = await createAdminClient().storage.from("member-wallpapers").download(path);
    if (file.error || !file.data) return reply("Wallpaper unavailable.", 404);
    // Discard downloaded bytes if access or the wallpaper changed while Storage responded.
    const latest = await client.rpc("get_member_wallpaper", { target_js_id: member });
    if (latest.error || latest.data?.object_path !== path) return reply("Wallpaper unavailable.", 404);
    return new Response(file.data, { headers: { ...headers, "Content-Type": "image/jpeg" } });
  } catch { return reply("Wallpaper unavailable.", 503); }
}

async function change(request: Request, removing: boolean) {
  if (!enabled() || (!removing && process.env.NEXT_PUBLIC_WALL_MEDIA_UPLOADS_ENABLED !== "true")) return reply("Not available.", 404);
  try {
    if (request.headers.get("origin") !== configuredApplicationOrigin()) return reply("Invalid request origin.", 403);
    const rawVersion = request.headers.get("x-wallpaper-version");
    if (!rawVersion || !/^\d{1,9}$/.test(rawVersion)) return reply("Refresh your wall before changing its wallpaper.", 400);
    const version = Number(rawVersion);
    if (!removing && !["image/jpeg", "image/png", "image/webp"].includes(request.headers.get("content-type")?.split(";")[0].trim() ?? "")) return reply("Choose a JPG, PNG or WebP photo.", 415);
    const client = await createClient();
    const { data: { user }, error } = await client.auth.getUser();
    if (error || !user) return reply("Please sign in again.", 401);
    const current = await client.rpc("get_my_wallpaper");
    if (current.error || !current.data) return reply("Wallpaper editing is unavailable for this account.", 403);
    if (current.data.version !== version) return reply("Your wallpaper changed elsewhere. Refresh first.", 409);
    const limit = await consumeDurableRateLimit({ bucket: "member-wallpaper-change", subject: user.id, limit: 10, windowSeconds: 3600 });
    if (!limit.allowed) return reply("Too many wallpaper changes. Please try again later.", 429);
    let objectPath: string | null = null;
    if (!removing) {
      let bytes: Buffer;
      try { bytes = await normalizeWallpaper(await readWallpaperBody(request)); }
      catch { return reply("Choose a valid JPG, PNG or WebP photo, at least 300 × 200 pixels and no larger than 5 MB.", 400); }
      const requestId = randomUUID();
      objectPath = `${user.id}/${requestId}.jpg`;
      // Charge durable account/global capacity before any privileged upload.
      // Uncertain uploads retain their reservation; no automatic quota release.
      const reservation = await client.rpc("reserve_wallpaper_upload", { request_id: requestId, byte_size: bytes.length, expected_version: version });
      if (reservation.error || reservation.data !== objectPath) return reply("The wallpaper upload could not be reserved. Refresh before retrying.", ["PT409", "40001"].includes(reservation.error?.code ?? "") ? 409 : 503);
      const upload = await createAdminClient().storage.from("member-wallpapers").upload(objectPath, bytes, { contentType: "image/jpeg", upsert: false, cacheControl: "0" });
      if (upload.error) return reply("The wallpaper could not be uploaded.", 503);
    }
    const saved = await client.rpc("set_my_wallpaper", { object_path: objectPath, expected_version: version });
    // Never delete bytes after an ambiguous response: the DB may have committed.
    if (saved.error || !saved.data) return reply("Could not confirm the wallpaper change. Refresh before retrying.", ["PT409", "40001"].includes(saved.error?.code ?? "") ? 409 : 503);
    return NextResponse.json({ version: saved.data.version, has_photo: saved.data.has_photo }, { headers });
  } catch { return reply("Wallpaper editing is temporarily unavailable.", 503); }
}
export async function POST(request: Request) { return change(request, false); }
export async function DELETE(request: Request) { return change(request, true); }
