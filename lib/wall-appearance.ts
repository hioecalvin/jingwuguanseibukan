/** Shared, allowlisted presentation. Never stores CSS, HTML, URLs or official records. */
export const wallThemes = {
  ink: { label: "Ink", background: "#101419", panel: "#19212b", text: "#f3f4f6", accent: "#7dd3fc" },
  ocean: { label: "Ocean", background: "#08232c", panel: "#10343e", text: "#ecfeff", accent: "#67e8f9" },
  forest: { label: "Forest", background: "#10271d", panel: "#1b382a", text: "#f0fdf4", accent: "#86efac" },
  plum: { label: "Plum", background: "#29182e", panel: "#3c2542", text: "#fdf4ff", accent: "#f0abfc" },
} as const;
export const wallBackgrounds = {
  plain: { label: "Plain", image: "none", size: "auto" },
  glow: { label: "Soft glow", image: "radial-gradient(ellipse at top right, rgba(255,255,255,0.10), transparent 65%)", size: "auto" },
  dots: { label: "Dotted", image: "radial-gradient(rgba(255,255,255,0.10) 1px, transparent 1px)", size: "18px 18px" },
  lines: { label: "Diagonal", image: "repeating-linear-gradient(135deg, transparent, transparent 20px, rgba(255,255,255,0.035) 20px, rgba(255,255,255,0.035) 22px)", size: "auto" },
} as const;
export type WallAppearance = { theme: keyof typeof wallThemes; background: keyof typeof wallBackgrounds; version: number };
export const defaultWallAppearance: WallAppearance = { theme: "ink", background: "plain", version: 0 };

export function parseWallAppearance(value: unknown): WallAppearance {
  if (typeof value !== "object" || value === null) throw new Error("Invalid wall appearance");
  const item = value as Record<string, unknown>;
  if (typeof item.theme !== "string" || !Object.hasOwn(wallThemes, item.theme)
    || typeof item.background !== "string" || !Object.hasOwn(wallBackgrounds, item.background)
    || typeof item.version !== "number" || !Number.isSafeInteger(item.version) || item.version < 0) {
    throw new Error("Invalid wall appearance");
  }
  return { theme: item.theme as WallAppearance["theme"], background: item.background as WallAppearance["background"], version: item.version };
}
