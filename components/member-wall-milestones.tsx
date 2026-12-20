"use client";

import { useEffect, useState } from "react";
import { createClient } from "@/lib/supabase/client";
import { daysAtRank, rankCalendarDate } from "@/lib/rank-duration";
import { formatDate } from "@/lib/format-date";

type Entry = { date: string; title: string };
type Enrollment = {
  class_name: string;
  joined_date: string | null;
  membership_id: string | null;
  rank_name: string | null;
};

async function milestones(memberId: string, signal: AbortSignal) {
  const client = createClient();
  const { data, error } = await client.rpc("get_member_profile_by_js_id", { target_js_id: memberId });
  if (error || data?.is_self !== true || data.member_id !== memberId || !Array.isArray(data.enrollments)) {
    throw Error("Unable to verify owner");
  }
  const today = rankCalendarDate();
  const valid = (value: unknown): value is string =>
    typeof value === "string" && !value.startsWith("0000-") && daysAtRank(value, today) !== null;
  const rows = await Promise.all((data.enrollments as Enrollment[]).map(async enrollment => {
    const entries: Entry[] = [];
    const name = enrollment.class_name?.trim();
    if (!name || signal.aborted) return entries;
    if (valid(enrollment.joined_date)) {
      entries.push({ date: enrollment.joined_date, title: "Joined " + name });
    }
    // A current dojo is not necessarily the location at the time of joining.
    if (enrollment.membership_id && enrollment.rank_name) {
      const rank = await client.rpc("get_membership_current_rank_date", {
        target_membership_id: enrollment.membership_id,
      });
      if (rank.error) throw Error("Rank unavailable");
      if (valid(rank.data)) {
        entries.push({ date: rank.data, title: name + " · " + enrollment.rank_name });
      }
    }
    return entries;
  }));
  return rows.flat().sort((a, b) => b.date.localeCompare(a.date) || a.title.localeCompare(b.title));
}

function MilestoneList({ memberId }: { memberId: string }) {
  const [items, setItems] = useState<Entry[] | null>(null);
  const [error, setError] = useState(false);
  const [retry, setRetry] = useState(0);
  useEffect(() => {
    const controller = new AbortController();
    milestones(memberId, controller.signal).then(rows => {
      if (!controller.signal.aborted) setItems(rows);
    }).catch(() => {
      if (!controller.signal.aborted) setError(true);
    });
    return () => controller.abort();
  }, [memberId, retry]);
  if (error) return <p role="alert">Milestones are unavailable. <button type="button" className="min-h-11 underline"
    onClick={() => { setError(false); setRetry(value => value + 1); }}>Try again</button></p>;
  if (!items) return <p role="status">Loading milestones…</p>;
  if (!items.length) return <p>No class joining or current rank dates recorded yet.</p>;
  return <>
    <p className="mb-3 text-xs opacity-80">Class joining dates and current ranks from your member record.</p>
    <ol aria-label="My milestones" className="ml-1 space-y-4 border-l border-current/30 pl-4">
      {items.map((entry, i) => <li key={i} className="relative">
        <span aria-hidden className="absolute -left-[1.3rem] top-1.5 size-2 rounded-full bg-current"/>
        <time dateTime={entry.date} className="block text-xs opacity-80">{formatDate(entry.date)}</time>
        <span className="mt-1 block font-medium [overflow-wrap:anywhere]">{entry.title}</span>
      </li>)}
    </ol>
  </>;
}

export default function MemberWallMilestones({ memberId }: { memberId: string }) {
  const [open, setOpen] = useState(false);
  return <details onToggle={event => setOpen(event.currentTarget.open)}
    className="mb-4 rounded-xl border border-current/20 px-3 text-sm open:pb-4">
    <summary className="min-h-11 cursor-pointer py-3 font-semibold">My milestones <span className="ml-1 text-xs font-normal opacity-80">Only you</span></summary>
    {open && <MilestoneList key={memberId} memberId={memberId}/>}
  </details>;
}
