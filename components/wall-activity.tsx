"use client";

import {useEffect, useEffectEvent, useRef, useState} from "react";


const zone = "Asia/Jakarta";
const exact = new Intl.DateTimeFormat("en-GB", {
  day: "numeric", month: "short", year: "numeric", hour: "2-digit", minute: "2-digit", timeZone: zone
});

export function ActivityTime({value, prefix=""}: {value?:string; prefix?:string}) {
  const [now, setNow] = useState<number|null>(null);
  useEffect(() => {
    if (!value) return;
    const tick = () => { if (!document.hidden) setNow(Date.now()); };
    tick();
    const timer = window.setInterval(tick, 60000);
    document.addEventListener("visibilitychange", tick);
    return () => {
      window.clearInterval(timer);
      document.removeEventListener("visibilitychange", tick);
    };
  }, [value]);
  if (!value) return null;
  const ms = Date.parse(value);
  if (!Number.isFinite(ms)) return null;
  const stamp = exact.format(ms)+" WIB";
  const elapsed = now === null ? -1 : Math.floor((now-ms)/60000);
  const label = elapsed<0 || elapsed>=1440 ? stamp :
    elapsed<1 ? "Just now" : elapsed<60 ? elapsed+" min ago" : Math.floor(elapsed/60)+" hr ago";
  return <time dateTime={value} title={stamp} className="text-xs font-normal opacity-80">
    {prefix}{label}{label!==stamp&&<span className="sr-only"> · {stamp}</span>}
  </time>;
}

export function activityVersion(items:unknown[]) {
  return JSON.stringify(items.slice(0,25));
}

type Props={
  scope:string;
  current:string;
  read:()=>Promise<string>;
  refresh:()=>void;
  busy?:boolean;
};

// Do not replace an open conversation while someone is writing. Fetch only
// the same authorized first page, and re-read it on the user's refresh.
export function ActivityUpdates({scope,current,read,refresh,busy}:Props) {
  const [pending,setPending]=useState<string|null>(null);
  const [offline,setOffline]=useState(false);
  const host=useRef<HTMLDivElement>(null);
  const snapshot=useEffectEvent(()=>({read,current,busy}));
  useEffect(()=>{
    let active=true,visible=true,running=false;
    const node=host.current?.parentElement;
    async function poll(){
      const initial=snapshot();
      if(!active||running||!visible||document.hidden||initial.busy)return;
      running=true;
      try{
        const next=await initial.read();
        if(!active||snapshot().busy||initial.current!==snapshot().current)return;
        setOffline(false);
        setPending(next===initial.current?null:initial.current);
      }catch{
        if(active)setOffline(true);
      }finally{running=false;}
    }
    const observer=typeof IntersectionObserver==="undefined"?null:new IntersectionObserver(([entry])=>{
      visible=entry.isIntersecting;
    });
    if(node)observer?.observe(node);
    const timer=window.setInterval(poll,60000);
    document.addEventListener("visibilitychange",poll);
    return ()=>{
      active=false;
      observer?.disconnect();
      window.clearInterval(timer);
      document.removeEventListener("visibilitychange",poll);
    };
  },[scope]);
  function requestRefresh(){
    const drafts=host.current?.parentElement?.querySelectorAll<HTMLTextAreaElement>('article textarea');
    if(drafts && Array.from(drafts).some(field=>field.value.trim()) &&
      !window.confirm("Refreshing will discard your unsaved comment. Refresh anyway?"))return;
    setPending(null);
    refresh();
  }
  const changed=pending===current;
  return <div ref={host} className="flex flex-wrap items-center justify-between gap-2 text-xs">
    <span aria-live="polite" aria-atomic="true" className="inline-flex items-center gap-2">
      <span aria-hidden className={"size-2 rounded-full "+(offline?"bg-amber-400":changed?"bg-sky-400":"bg-emerald-400")}/>
      {offline?"Couldn’t check for updates":changed?"New activity available":"Updates checked every minute"}
    </span>
    <button type="button" disabled={busy} onClick={requestRefresh}
      className={"inline-flex min-h-10 items-center gap-1.5 rounded-full px-3 font-semibold "+(changed?"bg-sky-300 text-neutral-950":"border border-current/30 hover:bg-current/10")}>
      <svg aria-hidden="true" width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2"><path d="M20 11a8 8 0 1 0-2 6M20 4v7h-7"/></svg>
      {changed?"Show updates":"Refresh"}
    </button>
  </div>;
}

export function ActivityHeading({type,children}:{type:"post"|"announcement"|"event"|"enrollment";children:React.ReactNode}){
 const color={post:"bg-sky-400/15 text-sky-300",announcement:"bg-violet-400/15 text-violet-300",event:"bg-amber-400/15 text-amber-300",enrollment:"bg-emerald-400/15 text-emerald-300"}[type];
 const icon={
   post:"M4 4h16v12H9l-5 4V4zm4 4h8m-8 4h5",
   announcement:"M4 9h4l12-5v16L8 15H4V9zm4 0v6l2 5H6l-1-5",
   event:"M4 5h16v15H4zm4-3v6m8-6v6M4 10h16m-12 5h3",
   enrollment:"M14 7a4 4 0 1 1-8 0 4 4 0 1 1 8 0M3 21v-2a7 6 0 0 1 13-3m3-5v8m-4-4h8"
 }[type];
 return <header className="flex min-w-0 items-start gap-3">
   <span aria-hidden className={"grid size-10 shrink-0 place-items-center rounded-full "+color}>
    <svg viewBox="0 0 24 24" className="size-5" stroke="currentColor" strokeWidth="1.7" strokeLinejoin="round" strokeLinecap="round" fill="none"><path d={icon}/></svg>
   </span>
   <div className="min-w-0 flex-1 space-y-0.5 [overflow-wrap:anywhere]">{children}</div>
 </header>;
}
