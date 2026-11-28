"use client";

import { useRef, useState } from "react";

type Item = { id: string; title: string; sort_order: number };
type Props = { items: Item[]; disabled: boolean; onSave: (ids: string[], expected: Record<string, number>) => Promise<void> };

export default function RepositoryContentOrder({ items, disabled, onSave }: Props) {
  const [order, setOrder] = useState<Item[] | null>(null);
  const [saving, setSaving] = useState(false);
  const [message, setMessage] = useState("");
  const [dragged, setDragged] = useState<string | null>(null);
  const expected = useRef<Record<string, number>>({});
  const lock = useRef(false);
  const pointer = useRef<{ id: number; item: string } | null>(null);

  function move(id: string, target: string) {
    if (disabled || lock.current || id === target) return;
    setOrder(current => {
      if (!current) return current;
      const from = current.findIndex(item => item.id === id);
      const to = current.findIndex(item => item.id === target);
      if (from < 0 || to < 0) return current;
      const next = [...current]; const [item] = next.splice(from, 1); next.splice(to, 0, item);
      return next;
    });
  }
  async function save() {
    if (!order || lock.current || disabled) return;
    lock.current = true; setSaving(true); setMessage("");
    try {
      await onSave(order.map(item => item.id), expected.current);
      setOrder(null); setMessage("Order saved.");
    } catch (error) {
      setMessage(error instanceof Error ? error.message : "The order could not be saved. Reload this tier before retrying.");
    } finally { lock.current = false; setSaving(false); }
  }
  return <div className="mt-4">
    {!order ? <button type="button" disabled={disabled || items.length < 2} className="rounded-lg border border-sky-700 px-4 py-2 text-sm text-sky-300 disabled:opacity-50"
      onClick={() => { expected.current = Object.fromEntries(items.map(item => [item.id, item.sort_order])); setOrder([...items]); setMessage(""); }}>Reorder content</button>
      : <section aria-label="Reorder repository content" className="rounded-xl border border-neutral-700 p-4">
        <p className="mb-3 text-sm text-neutral-400">Drag the handles to arrange this tier, then save. You can also use Move up or Move down.</p>
        <ol className="space-y-2">{order.map((item, index) => <li key={item.id} data-repository-order-id={item.id}
          className={`flex items-center gap-3 rounded-lg border p-3 ${dragged === item.id ? "border-sky-400 bg-sky-950/30" : "border-neutral-700"}`}>
          <button type="button" aria-label={`Drag ${item.title}`} disabled={disabled || saving}
            className="shrink-0 touch-none cursor-grab rounded border border-neutral-600 px-3 py-2 text-xl active:cursor-grabbing disabled:opacity-50"
            onPointerDown={event => { if (disabled || lock.current || !event.isPrimary || event.button !== 0) return; pointer.current = { id: event.pointerId, item: item.id }; setDragged(item.id); event.currentTarget.setPointerCapture(event.pointerId); }}
            onPointerMove={event => {
              if (pointer.current?.id !== event.pointerId) return;
              const target = document.elementFromPoint(event.clientX, event.clientY)?.closest<HTMLElement>("[data-repository-order-id]")?.dataset.repositoryOrderId;
              if (target) move(pointer.current.item, target);
              if (event.clientY < 70) window.scrollBy(0, -12); else if (event.clientY > window.innerHeight - 70) window.scrollBy(0, 12);
            }}
            onPointerUp={event => { if (pointer.current?.id === event.pointerId) { pointer.current = null; setDragged(null); event.currentTarget.releasePointerCapture(event.pointerId); } }}
            onPointerCancel={() => { pointer.current = null; setDragged(null); }}
            onLostPointerCapture={() => { pointer.current = null; setDragged(null); }}>↕</button>
          <span className="min-w-0 flex-1 break-words text-sm"><span className="mr-2 text-neutral-400">{index + 1}.</span>{item.title}</span>
          <div className="flex shrink-0 flex-col gap-1">
            <button type="button" aria-label={`Move ${item.title} up`} disabled={disabled || saving || index === 0} className="rounded border border-neutral-700 px-2 py-1 text-sm disabled:opacity-30" onClick={() => move(item.id, order[index - 1].id)}>↑</button>
            <button type="button" aria-label={`Move ${item.title} down`} disabled={disabled || saving || index === order.length - 1} className="rounded border border-neutral-700 px-2 py-1 text-sm disabled:opacity-30" onClick={() => move(item.id, order[index + 1].id)}>↓</button>
          </div>
        </li>)}</ol>
        <div className="mt-4 flex gap-3">
          <button type="button" disabled={disabled || saving} onClick={save} className="rounded-lg bg-sky-500 px-4 py-2 text-sm font-semibold text-black disabled:opacity-50">{saving ? "Saving order..." : "Save order"}</button>
          <button type="button" disabled={disabled || saving} onClick={() => { setOrder(null); setMessage(""); }} className="rounded-lg border border-neutral-700 px-4 py-2 text-sm disabled:opacity-50">Cancel</button>
        </div>
      </section>}
    <p role="status" aria-live="polite" className="mt-2 text-sm text-sky-300">{message}</p>
  </div>;
}
