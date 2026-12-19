"use client";
import { useEffect, useId, useRef, useState } from "react";

export type WallpaperState = { version: number; has_photo: boolean };
type Props = {
  memberId: string;
  initial: WallpaperState;
  canEdit: boolean;
  uploadsEnabled?: boolean;
  onSave?: (file: File | null, version: number) => Promise<WallpaperState>;
};
async function saveWallpaper(file: File | null, version: number): Promise<WallpaperState> {
  const response = await fetch("/api/account/wallpaper", {
    method: file ? "POST" : "DELETE", credentials: "same-origin",
    headers: { "x-wallpaper-version": String(version), ...(file ? { "content-type": file.type } : {}) }, body: file,
  });
  if (!response.ok) throw new Error("Wallpaper save failed");
  const value = await response.json();
  if (!Number.isSafeInteger(value.version) || value.version < 1 || typeof value.has_photo !== "boolean") throw new Error("Invalid wallpaper response");
  return { version: value.version, has_photo: value.has_photo };
}

/** Mount with the member profile as key; server-provided canEdit is presentation only. */
export default function MemberWallWallpaper({ memberId, initial, canEdit, uploadsEnabled = process.env.NEXT_PUBLIC_WALL_MEDIA_UPLOADS_ENABLED === "true", onSave = saveWallpaper }: Props) {
  const id = useId();
  const [saved, setSaved] = useState(initial);
  const [file, setFile] = useState<File | null>(null);
  const [preview, setPreview] = useState<string | null>(null);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");
  const [busy, setBusy] = useState(false);
  const sending = useRef(false);
  useEffect(() => {
    const url = file ? URL.createObjectURL(file) : null; setPreview(url);
    return () => { if (url) URL.revokeObjectURL(url); };
  }, [file]);
  const photo = canEdit && uploadsEnabled && preview ? preview : saved.has_photo ? `/api/account/wallpaper?member=${encodeURIComponent(memberId)}&v=${saved.version}` : null;
  async function change(next: File | null) {
    if (!canEdit || sending.current || (next && !uploadsEnabled)) return;
    sending.current = true; setBusy(true); setError(""); setNotice("");
    try {
      setSaved(await onSave(next, saved.version)); setFile(null);
      setNotice(next ? "Wallpaper saved for your wall visitors." : "Wallpaper removed.");
    } catch { setError("Could not confirm the change. Refresh your wall before retrying; your selected photo is still here."); }
    finally { sending.current = false; setBusy(false); }
  }
  return <section aria-label="Wall wallpaper" className="mb-4 min-w-0">
    <div hidden={!photo} className="h-44 overflow-hidden rounded-xl border border-white/10 bg-gradient-to-br from-slate-800 to-neutral-950 sm:h-60">
      {/* Authenticated same-origin route or owner-local preview only; never a public Storage URL. */}
      {/* eslint-disable-next-line @next/next/no-img-element */}
      {photo && <img key={photo} src={photo} alt="" className="h-full w-full object-cover" />}
    </div>
    {canEdit && <fieldset disabled={busy} className="mt-3 space-y-2 text-sm">
      {uploadsEnabled && <><label htmlFor={id} className="block">Wallpaper photo</label>
      <input id={id} type="file" accept="image/jpeg,image/png,image/webp" className="block w-full min-w-0 text-xs" onChange={event => {
        const candidate = event.target.files?.[0]; event.target.value = ""; setError(""); setNotice("");
        if (!candidate) return;
        if (!candidate.size || candidate.size > 5 * 1024 * 1024 || !["image/jpeg", "image/png", "image/webp"].includes(candidate.type)) {
          setError("Choose a JPG, PNG or WebP photo no larger than 5 MB."); return;
        }
        setFile(candidate);
      }} />
      <p className="text-xs text-neutral-400">Landscape photos work best. This does not replace your official portrait.</p></>}
      <div className="flex flex-wrap gap-2">
        {uploadsEnabled && file && <>
          <button type="button" className="rounded border px-3 py-2" onClick={() => void change(file)}>{busy ? "Saving…" : "Save wallpaper"}</button>
          <button type="button" className="rounded border px-3 py-2" onClick={() => { setFile(null); setError(""); }}>Cancel photo</button>
        </>}
        {saved.has_photo && (!uploadsEnabled || !file) && <button type="button" className="rounded border px-3 py-2" onClick={() => void change(null)}>{busy ? "Removing…" : "Remove wallpaper"}</button>}
      </div>
    </fieldset>}
    {error && <p role="alert" className="mt-2 text-sm text-red-300">{error}</p>}
    {notice && <p role="status" className="mt-2 text-sm text-emerald-300">{notice}</p>}
  </section>;
}
