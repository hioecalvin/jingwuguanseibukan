"use client";

import { useEffect, useMemo, useState } from "react";
import { createClient } from "@/lib/supabase/client";
import MemberIdLink from "@/components/member-id-link";
import type { DojoContact } from "@/lib/dojo-contact";
import { directoryRows, type DirectoryMember } from "@/lib/member-directory";

export default function DojoWallMembers({ rows }: { rows: DojoContact[] }) {
  const client = useMemo(() => createClient(), []);
  const [people, setPeople] = useState<DirectoryMember[] | null>(null);
  const [query, setQuery] = useState("");
  const [error, setError] = useState(false);
  const [retry, setRetry] = useState(0);

  useEffect(() => {
    let active = true;
    async function load() {
      try {
        const result = await client.rpc("get_my_member_directory_v3");
        if (result.error || !Array.isArray(result.data)) throw Error("Unavailable");
        // Use only the same class/dojo pairs visible in the existing directory.
        const matches = (result.data as DirectoryMember[]).map(person => ({
          ...person,
          enrollments: person.enrollments.filter(entry => rows.some(row =>
            row.class_name === entry.class_name && row.dojo_name === entry.home_dojo))
        }));
        if (active) setPeople(directoryRows(matches, "", "", "name").map(row => row.member));
      } catch {
        if (active) setError(true);
      }
    }
    void load();
    return () => { active = false; };
  }, [client, rows, retry]);

  if (error) return <p role="alert">Members could not be loaded. <button type="button" className="min-h-11 underline"
    onClick={() => { setError(false); setRetry(n => n+1); }}>Try again</button></p>;
  if (!people) return <p role="status">Loading members…</p>;
  const text = query.toLocaleLowerCase().trim().replace(/[-\s]/g, "");
  const filtered = people.filter(person =>
    [person.full_name, person.member_id].some(value => value?.toLocaleLowerCase().replace(/[-\s]/g, "").includes(text)));
  return <section className="mt-4" aria-label="Dojo members">
    <label className="block text-sm text-neutral-300">Find a member
      <input type="search" value={query} placeholder="Name or JS ID" onChange={e => setQuery(e.target.value)}
        className="mt-1 block min-h-11 w-full rounded-lg border border-neutral-700 bg-neutral-950 px-3 text-base text-white"/>
    </label>
    <p className="my-2 text-xs text-neutral-400" role="status">{filtered.length} {filtered.length === 1 ? "member" : "members"}</p>
    <ul className="divide-y divide-neutral-700">
      {filtered.map(person => <li key={person.member_id ?? person.full_name} className="py-3 text-sm [overflow-wrap:anywhere]">
        {person.member_id ? <MemberIdLink memberId={person.member_id}>{person.full_name} · {person.member_id}</MemberIdLink> : person.full_name}
        {person.enrollments.map((entry,i) => <p key={i} className="mt-1 text-neutral-300">
          {entry.class_name} · {entry.current_rank ?? "Rank not recorded"}
        </p>)}
      </li>)}
    </ul>
  </section>;
}
