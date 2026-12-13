"use client";

import { useId, useRef, useState, type ReactNode } from "react";
import { parseWallAppearance, wallBackgrounds, wallThemes, type WallAppearance } from "@/lib/wall-appearance";

type Props = {
  initial: WallAppearance;
  canEdit: boolean;
  children: ReactNode;
  /** The server binds this to the signed-in member, never a browser-supplied owner ID. */
  onSave: (appearance: WallAppearance) => Promise<WallAppearance>;
};

/** Mount with the profile ID as key so navigating to another member resets local drafts. */
export default function MemberWallAppearance({ initial, canEdit, children, onSave }: Props) {
  const id = useId();
  const [saved, setSaved] = useState(() => parseWallAppearance(initial));
  const [draft, setDraft] = useState(saved);
  const [editing, setEditing] = useState(false);
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState("");
  const [error, setError] = useState("");
  const sending = useRef(false);
  const visible = canEdit && editing ? draft : saved;
  const palette = wallThemes[visible.theme];
  const wallpaper = wallBackgrounds[visible.background];

  async function save() {
    if (!canEdit || sending.current) return;
    sending.current = true; setBusy(true); setMessage(""); setError("");
    try {
      const next = parseWallAppearance(await onSave({ ...draft, version: saved.version }));
      setSaved(next); setDraft(next); setEditing(false);
      setMessage("Wall appearance saved. Members who can view your wall will see this theme.");
    } catch {
      setError("Could not confirm this change. Refresh before retrying if your wall was changed elsewhere.");
    } finally { sending.current = false; setBusy(false); }
  }

  return <section aria-label="Member wall" data-theme={visible.theme} data-background={visible.background}
    className="min-w-0 rounded-2xl border border-white/10 p-4 sm:p-6"
    style={{ backgroundColor: palette.background, color: palette.text, backgroundImage: wallpaper.image, backgroundSize: wallpaper.size }}>
    {canEdit && <div className="mb-4">
      {!editing ? <button type="button" className="rounded-lg border px-3 py-2 text-sm" style={{ color: palette.accent }} onClick={() => { setDraft(saved); setEditing(true); setMessage(""); setError(""); }}>Customize my wall</button> :
        <fieldset disabled={busy} className="rounded-xl border border-white/20 p-3" style={{ backgroundColor: palette.panel }}>
          <legend className="px-1 text-sm font-semibold">Wall appearance</legend>
          <p className="mb-3 text-sm">Preview your theme here. Your records and official photograph stay unchanged.</p>
          <div className="grid gap-3 sm:grid-cols-2">
            <div><label htmlFor={`${id}-theme`} className="block text-sm">Theme</label>
              <select id={`${id}-theme`} className="mt-1 w-full rounded border px-3 py-2" style={{ backgroundColor: palette.panel }} value={draft.theme} onChange={e => setDraft({ ...draft, theme: e.target.value as WallAppearance["theme"] })}>
                {Object.entries(wallThemes).map(([value, theme]) => <option key={value} value={value}>{theme.label}</option>)}
              </select></div>
            <div><label htmlFor={`${id}-background`} className="block text-sm">Background</label>
              <select id={`${id}-background`} className="mt-1 w-full rounded border px-3 py-2" style={{ backgroundColor: palette.panel }} value={draft.background} onChange={e => setDraft({ ...draft, background: e.target.value as WallAppearance["background"] })}>
                {Object.entries(wallBackgrounds).map(([value, background]) => <option key={value} value={value}>{background.label}</option>)}
              </select></div>
          </div>
          <div className="mt-3 flex flex-wrap gap-2">
            <button type="button" className="rounded-lg border px-3 py-2 text-sm" onClick={() => void save()}>{busy ? "Saving…" : "Save appearance"}</button>
            <button type="button" className="rounded-lg border px-3 py-2 text-sm" onClick={() => { setDraft(saved); setEditing(false); setError(""); }}>Cancel</button>
          </div>
        </fieldset>}
    </div>}
    {error && <p role="alert" className="mb-3 rounded bg-red-950 p-2 text-sm text-red-100">{error}</p>}
    {message && <p role="status" className="mb-3 text-sm">{message}</p>}
    <div className="rounded-xl p-4" style={{ backgroundColor: palette.panel }}>{children}</div>
  </section>;
}
