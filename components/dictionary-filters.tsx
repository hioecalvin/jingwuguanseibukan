"use client";

import ClassLogo from "@/components/class-logo";
import type { EnrolledClass } from "@/lib/my-class";

export type DictionaryLanguage = "" | "japanese" | "chinese";

/** Classes must come from the authenticated enrollment reader, never a public catalog. */
export default function DictionaryFilters({ classes, selectedClass, language, search, onClass, onLanguage, onSearch }: {
  classes: EnrolledClass[];
  selectedClass: string;
  language: DictionaryLanguage;
  search: string;
  onClass: (id: string) => void;
  onLanguage: (language: DictionaryLanguage) => void;
  onSearch: (search: string) => void;
}) {
  return <div className="space-y-3">
    <fieldset className="flex flex-wrap gap-2">
      <legend className="mb-2 text-sm font-medium">Language</legend>
      {([["", "All languages"], ["japanese", "Japanese"], ["chinese", "Chinese"]] as const).map(([value, label]) =>
        <button key={value} type="button" aria-pressed={language === value} onClick={() => onLanguage(value)}
          className={`min-h-11 rounded-lg border px-3 py-2 text-sm ${language === value ? "border-sky-400 bg-sky-950 text-sky-200" : "border-neutral-700"}`}>{label}</button>)}
    </fieldset>
    <fieldset className="flex flex-wrap gap-2">
      <legend className="mb-2 text-sm font-medium">Martial arts</legend>
      {classes.map(item => <button key={item.id} type="button" aria-pressed={selectedClass === item.id} onClick={() => onClass(item.id)}
        className={`inline-flex min-h-11 items-center gap-2 rounded-lg border px-3 py-2 text-sm ${selectedClass === item.id ? "border-sky-400 bg-sky-950 text-sky-200" : "border-neutral-700"}`}>
        <ClassLogo name={item.name} compact /><span>{item.name}</span>
      </button>)}
      {classes.length === 0 && <p className="text-sm text-neutral-400">No enrolled classes available.</p>}
    </fieldset>
    <label className="block text-sm">Search dictionary
      <span className="mt-1 flex gap-2"><input type="search" value={search} maxLength={200} onChange={event => onSearch(event.target.value)}
        placeholder="Bahasa, kanji, hanzi, romaji or pinyin" className="min-h-11 min-w-0 flex-1 rounded-lg border border-neutral-700 bg-neutral-950 px-3" />
        {search && <button type="button" onClick={() => onSearch("")} className="min-h-11 rounded-lg border border-neutral-700 px-3">Clear</button>}
      </span>
    </label>
  </div>;
}
