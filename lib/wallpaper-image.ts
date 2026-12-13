import sharp from "sharp";

export const WALLPAPER_MAX_BYTES = 5 * 1024 * 1024;
export async function normalizeWallpaper(input: Buffer): Promise<Buffer> {
  if (!input.length || input.length > WALLPAPER_MAX_BYTES) throw new Error("Invalid wallpaper size");
  const options = { limitInputPixels: 20_000_000, failOn: "warning" as const };
  const meta = await sharp(input, options).metadata();
  if (!["jpeg", "png", "webp"].includes(meta.format ?? "") || (meta.pages ?? 1) !== 1
    || !meta.width || !meta.height || meta.width < 300 || meta.height < 200) throw new Error("Invalid wallpaper image");
  return sharp(input, options).rotate().resize({ width: 1920, height: 1920, fit: "inside", withoutEnlargement: true })
    .flatten({ background: "#101419" }).jpeg({ quality: 85 }).toBuffer();
}

export async function readWallpaperBody(request: Request): Promise<Buffer> {
  const reader = request.body?.getReader();
  if (!reader) throw new Error("Missing wallpaper");
  const parts: Uint8Array[] = []; let size = 0;
  try {
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      size += value.byteLength;
      if (size > WALLPAPER_MAX_BYTES) { await reader.cancel(); throw new Error("Wallpaper too large"); }
      parts.push(value);
    }
  } finally { reader.releaseLock(); }
  return Buffer.concat(parts, size);
}
