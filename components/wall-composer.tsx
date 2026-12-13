"use client";

import {useEffect, useId, useMemo, useRef, useState, type FormEvent} from "react";
import type {WallTagPage} from "@/lib/wall-publisher";

export type WallScopeChoice = {id: string; classId: string; dojoId: string; className: string; dojoName: string};
export type WallTagChoice = {recordId: string; memberId: string; name: string; scopeIds: readonly string[]};
export type WallPostDraft = {
  requestId: string;
  title: string;
  description: string;
  eventDate: string;
  eventTime: string | null;
  scopes: {classId: string; dojoId: string}[];
  taggedMemberIds: string[];
  images: File[];
};
type Props = {
  /** Server-approved publishing scopes and tag candidates, never a raw member-directory export. */
  allowedScopes: readonly WallScopeChoice[];
  tagCandidates: readonly WallTagChoice[];
  canPublish: boolean;
  uploadsEnabled?: boolean;
  schoolDate: string;
  schoolTime: string;
  schoolTimezone: string;
  onSubmit: (draft: WallPostDraft) => Promise<void>;
  loadTagCandidates?: (scopes: readonly WallScopeChoice[], search: string, afterId: string | null) => Promise<WallTagPage>;
};

const field = "w-full rounded-lg border border-neutral-700 bg-neutral-950 px-3 py-2 text-sm";
const maxImageBytes = 4 * 1024 * 1024;

export default function WallComposer({allowedScopes, tagCandidates, canPublish, uploadsEnabled = process.env.NEXT_PUBLIC_WALL_MEDIA_UPLOADS_ENABLED === "true", schoolDate, schoolTime, schoolTimezone, onSubmit, loadTagCandidates}: Props) {
  const id = useId();
  const [scopeIds,setScopeIds] = useState<string[]>([]);
  const [tags,setTags] = useState<string[]>([]);
  const [title,setTitle] = useState("");
  const [description,setDescription] = useState("");
  const [date,setDate] = useState(schoolDate);
  const [time,setTime] = useState("");
  const [search,setSearch] = useState("");
  const [images,setImages] = useState<File[]>([]);
  const [busy,setBusy] = useState(false);
  const [pendingDraft,setPendingDraft] = useState<WallPostDraft|null>(null);
  const [error,setError] = useState("");
  const [notice,setNotice] = useState("");
  const sending = useRef(false);
  const requestId = useRef<string | null>(null);
  const tagSequence=useRef(0),tagPaging=useRef(false);
  const [remoteCandidates,setRemoteCandidates]=useState<WallTagChoice[]>([]);
  const [retainedTags,setRetainedTags]=useState<WallTagChoice[]>([]);
  const [tagCursor,setTagCursor]=useState<string|null>(null);
  const [tagBusy,setTagBusy]=useState(false),[tagError,setTagError]=useState("");
  const [tagRefresh,setTagRefresh]=useState(0);
  const scopes = useMemo(()=>allowedScopes.filter(scope=>scopeIds.includes(scope.id)),[allowedScopes,scopeIds]);
  const candidates = useMemo(()=>loadTagCandidates?[...retainedTags,...remoteCandidates.filter(member=>!retainedTags.some(tag=>tag.recordId===member.recordId))]:tagCandidates,[loadTagCandidates,retainedTags,remoteCandidates,tagCandidates]);
  const eligible = useMemo(()=>candidates.filter(member=>member.scopeIds.some(scope=>scopes.some(choice=>choice.id===scope))),[candidates,scopes]);
  const selected = eligible.filter(member=>tags.includes(member.recordId));
  const visible = eligible.filter(member=>tags.includes(member.recordId) || `${member.memberId} ${member.name}`.toLocaleLowerCase().includes(search.trim().toLocaleLowerCase()))
    .sort((a,b)=>Number(tags.includes(b.recordId))-Number(tags.includes(a.recordId)) || a.name.localeCompare(b.name) || a.memberId.localeCompare(b.memberId));
  const [previews,setPreviews] = useState<string[]>([]);
  useEffect(()=>{
    if(!loadTagCandidates)return;
    const sequence=++tagSequence.current;let disposed=false;
    setRemoteCandidates([]);setTagCursor(null);setTagError("");tagPaging.current=false;
    if(!canPublish||!scopes.length){setTagBusy(false);return;}
    setTagBusy(true);
    void loadTagCandidates(scopes,search,null).then(page=>{
      if(disposed||sequence!==tagSequence.current)return;
      setRemoteCandidates(page.candidates);setTagCursor(page.next_cursor?.recordId??null);
    }).catch(()=>{if(!disposed&&sequence===tagSequence.current)setTagError("Members could not be loaded. Please try again.");})
      .finally(()=>{if(!disposed&&sequence===tagSequence.current)setTagBusy(false);});
    return ()=>{disposed=true;};
  },[canPublish,loadTagCandidates,scopes,search,tagRefresh]);
  async function moreTags(){
    if(!loadTagCandidates||!tagCursor||tagBusy||tagPaging.current)return;
    const sequence=tagSequence.current;tagPaging.current=true;setTagBusy(true);setTagError("");
    try{
      const page=await loadTagCandidates(scopes,search,tagCursor);
      if(sequence!==tagSequence.current)return;
      setRemoteCandidates(current=>[...current,...page.candidates.filter(candidate=>!current.some(member=>member.recordId===candidate.recordId))]);
      setTagCursor(page.next_cursor?.recordId??null);
    }catch{if(sequence===tagSequence.current)setTagError("More members could not be loaded. Please try again.");}
    finally{if(sequence===tagSequence.current){tagPaging.current=false;setTagBusy(false);}}
  }
  useEffect(()=>{
    const urls=images.map(file=>URL.createObjectURL(file));setPreviews(urls);
    return ()=>urls.forEach(url=>URL.revokeObjectURL(url));
  },[images]);
  const past = date<schoolDate || (date===schoolDate && time!=="" && time<schoolTime);
  const future = date>schoolDate || (date===schoolDate && time!=="" && time>schoolTime);

  function toggleScope(scopeId:string) {
    tagSequence.current++;
    const next=scopeIds.includes(scopeId)?scopeIds.filter(value=>value!==scopeId):[...scopeIds,scopeId];
    setScopeIds(next);
    // Removing a scope also removes tags that are no longer in any selected scope.
    setTags(current=>current.filter(tag=>candidates.some(member=>member.recordId===tag && member.scopeIds.some(scope=>next.includes(scope)))));
    setRetainedTags(current=>current.filter(member=>member.scopeIds.some(scope=>next.includes(scope))));
    setNotice("");
  }
  async function submit(event:FormEvent) {
    event.preventDefault();
    if(sending.current || !canPublish) return;
    setError("");setNotice("");
    if(!title.trim() || !description.trim() || !date || future || scopes.length===0) {
      setError("Choose a dojo, enter the event details and use an event date and time that have already passed.");return;
    }
    if(selected.length>100) {setError("Tag up to 100 members in one post.");return;}
    if(!uploadsEnabled && (pendingDraft?.images.length || images.length)) {setError("Photo uploads are unavailable. Discard this photo draft before creating a text post.");return;}
    sending.current=true;setBusy(true);
    try {
      requestId.current ??= crypto.randomUUID();
      const draft=pendingDraft??{requestId:requestId.current,title:title.trim(),description:description.trim(),eventDate:date,eventTime:time||null,
        scopes:scopes.map(scope=>({classId:scope.classId,dojoId:scope.dojoId})),taggedMemberIds:selected.map(member=>member.recordId),images:[...images]};
      setPendingDraft(draft);await onSubmit(draft);setPendingDraft(null);
      requestId.current=null;setTitle("");setDescription("");setTags([]);setRetainedTags([]);setImages([]);setDate(schoolDate);setTime("");setSearch("");
      setNotice("Posted to the selected walls.");
    } catch {
      setError("Publication could not be confirmed. Check the wall before retrying; your draft is still here.");
    } finally {sending.current=false;setBusy(false);}
  }

  if(!canPublish || allowedScopes.length===0) return null;
  return <section aria-label="Create wall post" className="rounded-xl border border-neutral-800 p-4">
    <h2 className="text-lg font-semibold">Post to a wall</h2>
    <p className="mt-1 text-sm text-neutral-400">Use the event’s actual date. Your posting time is recorded separately.</p>
    <form onSubmit={submit} className="mt-4 space-y-4">
      <fieldset disabled={busy||!!pendingDraft} className="space-y-4 disabled:opacity-60">
        <fieldset className="space-y-2"><legend className="text-sm font-medium">Class and dojo</legend>
          {[...allowedScopes].sort((a,b)=>Number(scopeIds.includes(b.id))-Number(scopeIds.includes(a.id)) || a.dojoName.localeCompare(b.dojoName)).map(scope=><label key={scope.id} className="flex items-center gap-2 text-sm">
            <input type="checkbox" checked={scopeIds.includes(scope.id)} onChange={()=>toggleScope(scope.id)} />{scope.dojoName} · {scope.className}
          </label>)}
        </fieldset>
        <div><label htmlFor={`${id}-title`} className="text-sm">Title</label><input id={`${id}-title`} className={field} required maxLength={160} value={title} onChange={e=>setTitle(e.target.value)} /></div>
        <div><label htmlFor={`${id}-description`} className="text-sm">Event details</label><textarea id={`${id}-description`} className={field} required rows={4} maxLength={5000} value={description} onChange={e=>setDescription(e.target.value)} /></div>
        <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
          <div><label htmlFor={`${id}-date`} className="text-sm">Event date</label><input id={`${id}-date`} className={`${field} min-w-0`} type="date" required max={schoolDate} value={date} onChange={e=>setDate(e.target.value)} /></div>
          <div><label htmlFor={`${id}-time`} className="text-sm">Event time (optional)</label><input id={`${id}-time`} className={`${field} min-w-0`} type="time" max={date===schoolDate?schoolTime:undefined} value={time} onChange={e=>setTime(e.target.value)} /></div>
        </div>
        <p className="text-xs text-neutral-400">Time zone: {schoolTimezone}. Leave the time blank if it is unknown.</p>
        {past && <p role="status" className="text-sm text-sky-300">Historical event: appears on the selected walls without a new Home Feed post or notification.</p>}
        <fieldset className="space-y-2"><legend className="text-sm font-medium">Tag members ({selected.length} selected)</legend>
          <label htmlFor={`${id}-search`} className="sr-only">Find member by name or JS ID</label><input id={`${id}-search`} type="search" maxLength={100} className={field} placeholder="Name or JS ID" value={search} onChange={e=>{tagSequence.current++;setSearch(e.target.value);}} />
          <p className="text-xs text-neutral-400">Selected members stay at the top for checking.</p>
          <div className="max-h-56 space-y-2 overflow-y-auto rounded-lg border border-neutral-800 p-2" aria-label="Members available to tag">
            {visible.map(member=><label key={member.recordId} className="flex items-center gap-2 text-sm">
              <input type="checkbox" checked={tags.includes(member.recordId)} onChange={()=>{
                const removing=tags.includes(member.recordId);
                setTags(current=>removing?current.filter(value=>value!==member.recordId):[...current,member.recordId]);
                setRetainedTags(current=>removing?current.filter(value=>value.recordId!==member.recordId):[...current,member]);
              }} />
              <span>{member.memberId} · {member.name}</span>
            </label>)}
            {visible.length===0&&!tagBusy && <p className="text-sm text-neutral-400">{scopes.length===0?"Choose a class and dojo first.":"No matching members."}</p>}
          </div>
          {tagBusy&&<p role="status" className="text-xs">Loading members…</p>}
          {tagError&&<p role="alert" className="text-sm text-red-300">{tagError}</p>}
          {tagError&&!tagCursor&&<button type="button" className="text-sm underline" onClick={()=>setTagRefresh(value=>value+1)}>Retry member search</button>}
          {tagCursor&&<button type="button" disabled={tagBusy} className="text-sm underline" onClick={()=>void moreTags()}>Load more members</button>}
        </fieldset>
        {uploadsEnabled && <div><label htmlFor={`${id}-images`} className="text-sm">Photos (optional, up to 6)</label>
          <input id={`${id}-images`} type="file" multiple accept="image/jpeg,image/png,image/webp" className={`${field} text-xs`} onChange={event=>{
            const added=Array.from(event.target.files??[]);event.target.value="";
            const next=[...images,...added];
            if(next.length>6 || next.some(file=>file.size===0 || file.size>maxImageBytes || !["image/jpeg","image/png","image/webp"].includes(file.type)) || next.reduce((sum,file)=>sum+file.size,0)>20*1024*1024) {
              setError("Use up to 6 JPG, PNG or WebP photos, at most 4 MiB each and 20 MiB altogether.");return;
            }
            setError("");setImages(next);
          }} />
          <ul className="mt-2 flex flex-wrap gap-3">{images.map((file,index)=><li key={`${file.name}-${index}`} className="w-24">
            {/* Local object URLs only. The server must decode/re-encode images before private storage. */}
            {/* eslint-disable-next-line @next/next/no-img-element */}
            {previews[index] && <img src={previews[index]} alt={`Selected photo ${index+1}`} className="h-20 w-24 rounded object-cover" />}
            <button type="button" className="mt-1 text-xs text-red-300" onClick={()=>setImages(current=>current.filter((_,i)=>i!==index))}>Remove photo {index+1}</button>
          </li>)}</ul>
        </div>}
      </fieldset>
      <button type="submit" disabled={busy || scopes.length===0 || future} className="rounded-lg bg-sky-400 px-4 py-2 text-sm font-semibold text-neutral-950 disabled:opacity-50">{busy?"Publishing…":pendingDraft?"Retry publication":"Publish wall post"}</button>
      {pendingDraft&&!busy&&<div className="space-y-2 text-xs text-neutral-300"><p>The unconfirmed draft is locked so a retry sends exactly the same post. Check the wall before starting another post.</p><button type="button" className="underline" onClick={()=>{setPendingDraft(null);requestId.current=null;setTitle("");setDescription("");setTags([]);setRetainedTags([]);setImages([]);setSearch("");setError("");}}>Discard unconfirmed draft</button><p>Discarding only clears this draft; it does not remove a post that was already saved.</p></div>}
      {error && <p role="alert" className="text-sm text-red-300">{error}</p>}
      {notice && <p role="status" className="text-sm text-emerald-300">{notice}</p>}
    </form>
  </section>;
}
