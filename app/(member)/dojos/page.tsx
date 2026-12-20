"use client";

import { useEffect, useLayoutEffect, useMemo, useState } from "react";
import DojoMartialArts from "@/components/dojo-martial-arts";
import SharedDojoContactDetails from "@/components/shared-dojo-contact-details";
import DojoProfileCard from "@/components/dojo-profile-card";
import DojoContactDetails from "@/components/dojo-contact-details";
import { createClient } from "@/lib/supabase/client";
import { dojoGroupKey, dojoGroupName } from "@/lib/dojo-groups";
import type { DojoContact } from "@/lib/dojo-contact";

export default function DojosPage() {
  const client = useMemo(() => createClient(), []);
  const [dojos, setDojos] = useState<DojoContact[]>([]);
  const [selectedDojo, setSelectedDojo] = useState("");
  const [search, setSearch] = useState("");
  const [error, setError] = useState("");
  const [loading, setLoading] = useState(true);
  const [retry, setRetry] = useState(0);
  useLayoutEffect(() => {
    const readDojo = () => new URLSearchParams(window.location.search).get("dojo") ?? "";
    // Initialize the deep link before input is possible. Only navigation clears a search.
    setSelectedDojo(readDojo());
    function syncLocation() {
      setSelectedDojo(readDojo());
      setSearch("");
    }
    window.addEventListener("popstate", syncLocation);
    window.addEventListener("dojo-view-change", syncLocation);
    return () => {
      window.removeEventListener("popstate", syncLocation);
      window.removeEventListener("dojo-view-change", syncLocation);
    };
  }, []);
  function showDirectory() {
    if (!selectedDojo) return;
    const url = new URL(window.location.href);
    url.searchParams.delete("dojo");
    url.hash = "";
    window.history.pushState(null, "", url.href);
    setSelectedDojo("");
    window.dispatchEvent(new Event("dojo-view-change"));
  }
  useEffect(() => {
    let active = true;
    async function load() {
      setLoading(true); setError("");
      const result = await client.rpc("get_dojo_contact_details");
      if (!active) return;
      if (result.error) setError("Dojos could not be loaded. Please try again.");
      else setDojos((result.data ?? []) as DojoContact[]);
      setLoading(false);
    }
    void load();
    return () => { active = false; };
  }, [client, retry]);
  const query = search.trim().toLocaleLowerCase();
  const grouped = useMemo(() => {
    const groups = new Map<string, { key: string; name: string; rows: DojoContact[] }>();
    for (const row of dojos) {
      const key = dojoGroupKey(row);
      const group = groups.get(key);
      if (group) group.rows.push(row);
      else groups.set(key, { key, name: dojoGroupName(row) ?? row.dojo_name, rows: [row] });
    }
    return groups;
  }, [dojos]);
  const filtered = [...grouped.values()].filter(group =>
    (!selectedDojo || group.rows.some(row => row.dojo_id === selectedDojo)) &&
    group.rows.some(row => (row.dojo_name + " " + row.class_name).toLocaleLowerCase().includes(query))
  );
  return <div className="mx-auto w-full max-w-6xl space-y-6">
    <header><h1 className="text-3xl font-bold">Dojos</h1><p className="mt-2 text-neutral-400">Find dojo locations, Instagram accounts and training schedules.</p></header>
    <label className="block" htmlFor="dojo-search">Search dojos<input id="dojo-search" type="search" value={search} onChange={event => { showDirectory(); setSearch(event.target.value); }} placeholder="Dojo or class" className="mt-2 block min-h-11 w-full rounded border border-neutral-600 bg-neutral-950 px-3 py-2" /></label>
    {selectedDojo && <button type="button" onClick={showDirectory} className="min-h-11 rounded border border-neutral-600 px-3">Show all dojos</button>}
    {loading && <p role="status">Loading dojos…</p>}
    {error && <div><p role="alert" className="text-red-200">{error}</p><button type="button" onClick={() => setRetry(value => value + 1)} className="mt-3 min-h-11 rounded border border-neutral-600 px-3 py-2">Retry dojos</button></div>}
    {!loading && !error && <div className={selectedDojo ? "mx-auto max-w-3xl" : "grid items-start gap-4 md:grid-cols-2"}>{filtered.map(group => <DojoProfileCard
      key={group.key} name={group.name} rows={group.rows} selectedDojo={selectedDojo}>
      <DojoMartialArts classes={group.rows.map(row => ({ dojoId: row.dojo_id, classId: row.class_id, name: row.class_name, active: row.active }))} />
      {group.key.startsWith("location-")
        ? <SharedDojoContactDetails dojoId={group.rows[0].dojo_id} />
        : <DojoContactDetails dojoId={group.rows[0].dojo_id} initialContact={group.rows[0]} />}
    </DojoProfileCard>)}</div>}
    {!loading && !error && !filtered.length && <p className="text-neutral-400">No dojos match your search.</p>}
  </div>;
}
