export type WallEmailPreference = { enabled: boolean; effective: boolean; can_enable: boolean; version: number };

export function parseWallEmailPreference(value: unknown): WallEmailPreference {
  if (!value || typeof value !== "object" || Array.isArray(value)) throw new Error("Invalid email preference");
  const p = value as Record<string, unknown>;
  if (typeof p.enabled !== "boolean" || typeof p.effective !== "boolean" || typeof p.can_enable !== "boolean"
    || typeof p.version !== "number" || !Number.isSafeInteger(p.version) || p.version < 0 || p.version > 2147483647
    || p.effective && (!p.enabled || !p.can_enable)) throw new Error("Invalid email preference");
  return { enabled: p.enabled, effective: p.effective, can_enable: p.can_enable, version: p.version };
}
