"use client";

import { useRef, useState } from "react";
import type { WallPost } from "@/lib/member-wall";

export default function WallPhotos({ post }: { post: WallPost }) {
  const dialog = useRef<HTMLDialogElement>(null);
  const touch = useRef<{ x: number; y: number } | null>(null);
  const [open, setOpen] = useState(false);
  const [index, setIndex] = useState(0);
  const [failed, setFailed] = useState(false);
  const count = post.photos.length;
  const source = (position: number) =>
    `/api/community/wall-photos?post=${encodeURIComponent(post.id)}&photo=${position}`;
  function show(next: number) {
    setFailed(false);
    setIndex((next + count) % count);
  }
  return <>
    <div className={"mt-3 grid gap-2 " + (count > 1 ? "grid-cols-2" : "grid-cols-1")} aria-label="Post photos">
      {post.photos.map((position, i) =>
        <button key={position} type="button" aria-label={`Open photo ${i + 1} of ${count}`}
          className="overflow-hidden rounded-lg bg-current/5 focus-visible:outline-2"
          onClick={() => { show(i); setOpen(true); dialog.current?.showModal(); }}>
          {/* Private same-origin reader checks visibility on every request. */}
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img src={source(position)} alt={`Photo ${position} for ${post.title}`} loading="lazy"
            className={count > 1 ? "aspect-square w-full object-cover" : "max-h-96 w-full object-contain"}/>
        </button>)}
    </div>
    <dialog ref={dialog} onClose={() => setOpen(false)} aria-label={post.title + " photos"}
      className="fixed inset-0 m-auto w-[96vw] max-w-4xl rounded-xl bg-neutral-950 p-3 text-white backdrop:bg-black/85"
      onKeyDown={event => {
        if (count > 1 && (event.key === "ArrowLeft" || event.key === "ArrowRight")) {
          event.preventDefault();
          show(index + (event.key === "ArrowLeft" ? -1 : 1));
        }
      }}>
      <div className="mb-2 flex items-center justify-between gap-3">
        <p aria-live="polite" className="text-sm">Photo {index + 1} of {count}</p>
        <button type="button" className="min-h-11 rounded-lg border border-white/30 px-4"
          onClick={() => dialog.current?.close()}>Close</button>
      </div>
      <div className="grid min-h-32 place-items-center" onTouchStart={e => {
        const first = e.touches[0];
        touch.current = e.touches.length === 1 ? { x: first.clientX, y: first.clientY } : null;
      }} onTouchCancel={() => { touch.current = null; }} onTouchEnd={e => {
        const start = touch.current;
        touch.current = null;
        if (count < 2 || !start || !e.changedTouches.length) return;
        const end = e.changedTouches[0];
        const dx = end.clientX - start.x;
        if (Math.abs(dx) > Math.max(48, Math.abs(end.clientY - start.y) * 2)) show(index + (dx < 0 ? 1 : -1));
      }}>
        {!open ? null : failed ? <p role="status">This photo is unavailable.</p> :
          // eslint-disable-next-line @next/next/no-img-element
          <img key={index} src={source(post.photos[index])} alt={post.title + " · " + (index + 1)}
            loading="lazy" onError={() => setFailed(true)} className="max-h-[65dvh] w-full object-contain"/>}
      </div>
      {count > 1 && <div className="mt-2 flex justify-between gap-2">
        <button type="button" className="min-h-11 rounded-lg bg-white/10 px-4" onClick={() => show(index - 1)}>Previous</button>
        <button type="button" className="min-h-11 rounded-lg bg-white/10 px-4" onClick={() => show(index + 1)}>Next</button>
      </div>}
    </dialog>
  </>;
}
