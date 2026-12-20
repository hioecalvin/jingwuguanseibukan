"use client";

import { useEffect, useId, useState, type ReactNode } from "react";
import DojoWallPanel from "@/components/dojo-wall-panel";
import DojoWallMembers from "@/components/dojo-wall-members";
import DojoLogo from "@/components/dojo-logo";
import type { DojoContact } from "@/lib/dojo-contact";

const tabs = ["Overview", "Wall", "Members"] as const;
type Tab = typeof tabs[number];

export default function DojoProfileCard({ name, rows, selectedDojo, children }: {
  name: string; rows: DojoContact[]; selectedDojo: string; children: ReactNode;
}) {
  const id = useId();
  const [tab, setTab] = useState<Tab>("Overview");
  const [opened, setOpened] = useState(false);
  const enabled = process.env.NEXT_PUBLIC_MEMBER_WALLS_ENABLED === "true";
  const dojo = rows.find(row => row.dojo_id === selectedDojo)?.dojo_id ?? rows[0].dojo_id;
  useEffect(() => {
    function sync() {
      const url = new URL(window.location.href);
      const active = url.searchParams.get("dojo") === dojo;
      const next = active && url.hash === "#wall" ? "Wall" : active && url.hash === "#members" ? "Members" : "Overview";
      if (next === "Wall") setOpened(true);
      setTab(next);
    }
    sync();
    window.addEventListener("popstate", sync);
    window.addEventListener("hashchange", sync);
    window.addEventListener("dojo-view-change", sync);
    return () => {
      window.removeEventListener("popstate", sync);
      window.removeEventListener("hashchange", sync);
      window.removeEventListener("dojo-view-change", sync);
    };
  }, [dojo]);

  function select(next: Tab) {
    if (next === tab) return;
    const url = new URL(window.location.href);
    url.searchParams.set("dojo", dojo);
    url.hash = next === "Overview" ? "" : next.toLowerCase();
    window.history.pushState(null, "", url.href);
    window.dispatchEvent(new Event("dojo-view-change"));
    if (next === "Wall") setOpened(true);
    setTab(next);
  }

  return <article className="min-w-0 rounded-xl border border-neutral-800 bg-neutral-900 p-4 sm:p-5">
    <h2 className="flex items-center gap-3 text-xl font-semibold"><span aria-hidden="true"><DojoLogo name={name} /></span>{name}</h2>
    {enabled ? <>
      <div role="tablist" aria-label={name} className="my-4 flex gap-1 rounded-xl bg-neutral-950 p-1">
        {tabs.map((label, index) => <button type="button" key={label}
          role="tab" id={id+label} aria-selected={tab===label} aria-controls={id+label+"Panel"}
          tabIndex={tab===label ? 0 : -1}
          onClick={() => select(label)}
          onKeyDown={event => {
            const step = event.key === "ArrowRight" ? 1 : event.key === "ArrowLeft" ? -1 : 0;
            if (!step && event.key !== "Home" && event.key !== "End") return;
            event.preventDefault();
            const target = step ? (index + step + tabs.length) % tabs.length : event.key === "Home" ? 0 : tabs.length-1;
            document.getElementById(id+tabs[target])?.focus();
          }}
          className="min-h-11 flex-1 rounded-lg text-xs font-semibold text-neutral-300 hover:bg-neutral-800 focus-visible:outline-2 focus-visible:outline-sky-300 aria-selected:bg-sky-300 aria-selected:text-neutral-950 sm:text-sm">{label}</button>)}
      </div>
      <div role="tabpanel" id={id+"OverviewPanel"} aria-labelledby={id+"Overview"} hidden={tab!=="Overview"}>{children}</div>
      <div role="tabpanel" id={id+"WallPanel"} aria-labelledby={id+"Wall"} hidden={tab!=="Wall"}>
        {opened && <DojoWallPanel key={dojo} rows={rows} initialDojoId={dojo}/>}
      </div>
      <div role="tabpanel" id={id+"MembersPanel"} aria-labelledby={id+"Members"} hidden={tab!=="Members"}>
        {tab==="Members" && <DojoWallMembers rows={rows}/>}
      </div>
    </> : children}
  </article>;
}
