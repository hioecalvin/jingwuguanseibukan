export type ClassLearningContext = { id: string; name: string; active: boolean; description: string; revision: number; enrolled: boolean; can_manage: boolean };
export type DictionaryEntry = { id: string; class_id: string; language: "japanese" | "chinese"; script: string; pronunciation: string; bahasa: string; status: "draft" | "published" | "archived"; revision: number; martial_arts: { id: string; name: string }[] };
export const classIdPattern = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
function object(value: unknown): Record<string, unknown> { if (!value || typeof value !== "object" || Array.isArray(value)) throw Error("Invalid class response"); return value as Record<string, unknown>; }
function string(value: unknown, limit: number) { if (typeof value !== "string" || value.length > limit) throw Error("Invalid class text"); return value; }
export function parseClassContext(value: unknown, expectedId: string): ClassLearningContext {
 const r = object(value);
 if (r.id !== expectedId || !classIdPattern.test(expectedId) || typeof r.active !== "boolean" || typeof r.enrolled !== "boolean" || typeof r.can_manage !== "boolean" || !Number.isSafeInteger(r.revision) || Number(r.revision) < 0) throw Error("Invalid class context");
 return { id: expectedId, name: string(r.name, 1000), description: string(r.description, 12000), active: r.active, enrolled: r.enrolled, can_manage: r.can_manage, revision: Number(r.revision) };
}
export function parseDictionaryPage(value: unknown, expectedClass: string) {
 const r = object(value);
 if (!Array.isArray(r.items) || r.items.length > 50 || typeof r.can_manage !== "boolean") throw Error("Invalid dictionary page");
 const items: DictionaryEntry[] = r.items.map(value => {
  const e = object(value);
  if (e.class_id !== expectedClass || typeof e.id !== "string" || !classIdPattern.test(e.id) || !["japanese", "chinese"].includes(String(e.language)) || !["draft", "published", "archived"].includes(String(e.status)) || !Number.isSafeInteger(e.revision) || Number(e.revision) < 1 || !Array.isArray(e.martial_arts) || e.martial_arts.length !== 1) throw Error("Invalid dictionary entry");
  const art = object(e.martial_arts[0]); if (art.id !== expectedClass) throw Error("Wrong martial art");
  if (!r.can_manage && e.status !== "published") throw Error("Unpublished entry");
  return { id: e.id, class_id: expectedClass, language: e.language as DictionaryEntry["language"], script: string(e.script, 300), pronunciation: string(e.pronunciation, 500), bahasa: string(e.bahasa, 4000), status: e.status as DictionaryEntry["status"], revision: Number(e.revision), martial_arts: [{ id: expectedClass, name: string(art.name, 1000) }] };
 });
 if (new Set(items.map(e => e.id)).size !== items.length) throw Error("Duplicate dictionary entries");
 let next: string | null = null;
 if (r.next_cursor !== null) { const c = object(r.next_cursor); if (typeof c.id !== "string" || c.id !== items.at(-1)?.id) throw Error("Invalid dictionary cursor"); next = c.id; }
 return { items, next, canManage: r.can_manage };
}
