"use client";

import { useEffect, useId, useMemo, useRef, useState } from "react";
import { createClient } from "@/lib/supabase/client";

type Choice = { enabled: boolean; eligible: boolean; effective: boolean; version: number };

function readChoice(value: unknown): Choice {
  if (!value || typeof value !== "object") throw new Error("Unavailable");
  const { enabled, eligible, effective, version } = value as Record<string, unknown>;
  if (typeof enabled !== "boolean" || typeof eligible !== "boolean" ||
      typeof effective !== "boolean" || typeof version !== "number" ||
      !Number.isSafeInteger(version) || version < 0 || (effective && !(enabled && eligible))) {
    throw new Error("Invalid anniversary preference");
  }
  return { enabled, eligible, effective, version };
}

export default function MemberAnniversaryPreference() {
  const client = useMemo(() => createClient(), []);
  const inputId = useId();
  const saving = useRef(false);
  const [saved, setSaved] = useState<Choice | null>(null);
  const [checked, setChecked] = useState(false);
  const [busy, setBusy] = useState(true);
  const [message, setMessage] = useState("");
  const [reload, setReload] = useState(0);

  useEffect(() => {
    let current = true;
    async function load() {
      setBusy(true);
      setSaved(null);
      setMessage("");
      try {
        const result = await client.rpc("get_my_anniversary_preference");
        if (result.error) throw new Error("Unavailable");
        const choice = readChoice(result.data);
        if (current) {
          setSaved(choice);
          setChecked(choice.enabled);
        }
      } catch {
        if (current) setMessage("Could not load your anniversary preference.");
      } finally {
        if (current) setBusy(false);
      }
    }
    void load();
    return () => { current = false; };
  }, [client, reload]);

  async function save() {
    if (saving.current || !saved || busy) return;
    saving.current = true;
    setBusy(true);
    setMessage("");
    try {
      const result = await client.rpc("save_my_anniversary_preference", {
        enable_anniversary: checked, expected_version: saved.version,
      });
      if (result.error) throw new Error("Unconfirmed");
      const choice = readChoice(result.data);
      setSaved(choice);
      setChecked(choice.enabled);
      setMessage("Anniversary preference saved.");
    } catch {
      setSaved(null);
      setMessage("Could not confirm your choice. Reload to check it before trying again.");
    } finally {
      setBusy(false);
      saving.current = false;
    }
  }

  return (
    <section aria-label="JS membership anniversary" className="mt-4 rounded-xl border border-neutral-700 p-4" aria-busy={busy}>
      <h2 className="font-semibold">JS membership anniversary</h2>
      <p className="mt-2 text-sm text-neutral-400">
        Share your name and completed years with JS on your wall and in the community feed on your original joining anniversary. Turning this off stops future posts.
      </p>
      {saved && <>
        <label htmlFor={inputId} className="mt-2 flex min-h-11 items-center gap-3">
          <input id={inputId} type="checkbox" checked={checked}
            disabled={busy || (!saved.eligible && !checked)}
            onChange={event => { setChecked(event.target.checked); setMessage(""); }} />
          Celebrate my JS anniversary
        </label>
        {!saved.eligible && <p className="mb-2 text-sm text-neutral-400">Available to adult members with an active enrollment and a verified original JS joining date.</p>}
        {saved.enabled && !saved.effective && <p className="mb-2 text-sm text-amber-200">Your anniversary posts are paused. {saved.eligible ? "Confirm again to use the updated record." : "You can still turn this off."}</p>}
        <button type="button" className="min-h-11 rounded border px-3 text-sm"
          disabled={busy || (checked === saved.enabled && !(checked && saved.eligible && !saved.effective))}
          onClick={() => void save()}>Save anniversary preference</button>
      </>}
      {busy && !saved && <p role="status">Loading anniversary preference…</p>}
      {message && <p role="status" className="mt-2 text-sm">{message}</p>}
      {!busy && !saved && <button type="button" className="mt-2 min-h-11 rounded border px-3 text-sm" onClick={() => setReload(n => n + 1)}>Reload anniversary preference</button>}
    </section>
  );
}
