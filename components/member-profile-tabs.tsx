"use client";

import { useEffect, useId, useRef, useState, type ReactNode } from "react";
import MemberWallPanel from "@/components/member-wall-panel";

type Props = { memberId?: string | null; children: ReactNode; enabled: boolean };

export default function MemberProfileTabs({ memberId, enabled, children }: Props) {
  if (!enabled || !memberId) return <>{children}</>;
  return <ProfileTabs key={memberId} memberId={memberId}>{children}</ProfileTabs>;
}

function ProfileTabs({ memberId, children }: { memberId: string; children: ReactNode }) {
  const id = useId();
  const buttons = useRef<Array<HTMLButtonElement | null>>([]);
  const [onWall, setOnWall] = useState(false);
  const [visited, setVisited] = useState(false);

  useEffect(() => {
    function readLocation() {
      const wall = window.location.hash === "#wall";
      if (wall) setVisited(true);
      setOnWall(wall);
    }
    readLocation();
    window.addEventListener("popstate", readLocation);
    window.addEventListener("hashchange", readLocation);
    return () => {
      window.removeEventListener("popstate", readLocation);
      window.removeEventListener("hashchange", readLocation);
    };
  }, []);

  function select(wall: boolean) {
    if (wall === onWall) return;
    const url = new URL(window.location.href);
    url.hash = wall ? "wall" : "";
    window.history.pushState(null, "", url.href);
    if (wall) setVisited(true);
    setOnWall(wall);
  }

  return <>
    <div role="tablist" aria-label="Member profile" className="mt-5 flex rounded-xl border border-neutral-800 bg-neutral-900 p-1 sm:max-w-sm">
      {["Profile", "Wall"].map((label, i) => {
        const active = onWall === (i === 1);
        return <button key={label} type="button" role="tab" id={id+"-tab-"+i}
          aria-selected={active} aria-controls={id+"-panel-"+i} tabIndex={active ? 0 : -1}
          ref={button => { buttons.current[i] = button; }}
          onClick={() => select(i === 1)}
          onKeyDown={event => {
            if (!["ArrowLeft", "ArrowRight", "Home", "End"].includes(event.key)) return;
            event.preventDefault();
            const next = event.key === "Home" ? 0 : event.key === "End" ? 1 : 1-i;
            buttons.current[next]?.focus();
          }}
          className="inline-flex min-h-11 flex-1 items-center justify-center gap-2 rounded-lg text-sm font-semibold text-neutral-300 hover:bg-neutral-800 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-sky-300 aria-selected:bg-sky-300 aria-selected:text-neutral-950">
          <svg width="18" height="18" viewBox="0 0 24 24" aria-hidden="true" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round">
            {i === 0 ? <><circle cx="12" cy="7.5" r="4"/><path d="M4 21a8 7 0 0 1 16 0"/></> :
              <path d="M4 4h16v13H9l-5 4V4Zm4 5h8m-8 4h5"/>}
          </svg>
          {label}
        </button>;
      })}
    </div>
    <div id={id+"-panel-0"} role="tabpanel" aria-labelledby={id+"-tab-0"} hidden={onWall}
      tabIndex={0} className="min-w-0 space-y-5">{children}</div>
    {/* Load on first visit. Keep both panels mounted after that to retain unsaved edits. */}
    <div id={id+"-panel-1"} role="tabpanel" aria-labelledby={id+"-tab-1"} hidden={!onWall}
      tabIndex={0} className="mt-4 min-w-0 max-w-3xl">
      {visited && <MemberWallPanel memberId={memberId}/>}
    </div>
  </>;
}
