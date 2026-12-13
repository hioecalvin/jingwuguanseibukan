"use client";

import {useEffect,useId,useRef,useState,type FormEvent} from "react";
import {createAppointmentDraft,type AppointmentDraft,type AppointmentPage,type AppointmentPublication,type AppointmentScopeChoice,type AppointmentSource} from "@/lib/wall-instructor-publication";

type Props={allowedScopes:readonly AppointmentScopeChoice[];schoolDate:string;
 loadSources:(scopes:readonly AppointmentScopeChoice[],search:string,after:string|null)=>Promise<AppointmentPage>;
 loadPublication:(source:AppointmentSource)=>Promise<AppointmentPublication|null>;
 onSubmit:(draft:AppointmentDraft)=>Promise<AppointmentPublication>};
const field="w-full rounded-lg border border-neutral-700 bg-neutral-950 px-3 py-2 text-sm";
const button="rounded-lg border border-neutral-600 px-3 py-2 text-sm disabled:opacity-50";

export default function WallInstructorComposer({allowedScopes,schoolDate,loadSources,loadPublication,onSubmit}:Props){
 const label=useId(),generation=useRef(0),sending=useRef(false),mounted=useRef(true);
 const [classId,setClassId]=useState(""),[scopeIds,setScopeIds]=useState<string[]>([]),[search,setSearch]=useState("");
 const [page,setPage]=useState<AppointmentPage|null>(null),[source,setSource]=useState<AppointmentSource|null>(null);
 const [existing,setExisting]=useState<AppointmentPublication|null>(null),[ready,setReady]=useState(false);
 const [date,setDate]=useState(""),[note,setNote]=useState(""),[confirmed,setConfirmed]=useState(false),[retract,setRetract]=useState(false);
 const [loading,setLoading]=useState(false),[busy,setBusy]=useState(false),[pending,setPending]=useState<AppointmentDraft|null>(null);
 const [error,setError]=useState(""),[notice,setNotice]=useState("");
 useEffect(()=>{mounted.current=true;return()=>{mounted.current=false;};},[]);
 const scopes=allowedScopes.filter(s=>s.classId===classId&&scopeIds.includes(s.id));
 const classes=[...new Map(allowedScopes.map(s=>[s.classId,{id:s.classId,name:s.className}])).values()];
 function clearSelection(){generation.current++;setPage(null);setSource(null);setExisting(null);setReady(false);setDate("");setNote("");setConfirmed(false);setRetract(false);setLoading(false);setError("");setNotice("");}
 function changeScope(value:string,checked:boolean){
  if(source&&ready){generation.current++;setPage(null);setConfirmed(false);setError("");setNotice("");}
  else clearSelection();
  setScopeIds(ids=>checked?[...ids,value]:ids.filter(id=>id!==value));
 }
 async function find(after:string|null=null){
  if(!scopes.length||pending||sending.current)return;const ticket=++generation.current;
  setLoading(true);setError("");setSource(null);setReady(false);setNotice("");
  try{const result=await loadSources(scopes,search.trim(),after);if(mounted.current&&ticket===generation.current)setPage(result);}
  catch{if(mounted.current&&ticket===generation.current){setPage(null);setError("Appointments could not be loaded. Check your scope and try again.");}}
  finally{if(mounted.current&&ticket===generation.current)setLoading(false);}
 }
 async function select(item:AppointmentSource){
  if(pending||sending.current)return;const ticket=++generation.current;
  setSource(item);setReady(false);setExisting(null);setDate("");setNote("");setConfirmed(false);setRetract(false);setLoading(true);setError("");setNotice("");
  try{const saved=await loadPublication(item);if(!mounted.current||ticket!==generation.current)return;
   setExisting(saved);setDate(saved?.date??"");setReady(true);
   if(saved)setScopeIds(saved.scopes.map(s=>`${s.classId}:${s.dojoId}`));
  }catch{if(mounted.current&&ticket===generation.current)setError("The saved appointment could not be checked. Select it again to retry.");}
  finally{if(mounted.current&&ticket===generation.current)setLoading(false);}
 }
 async function submit(event:FormEvent){
  event.preventDefault();if(sending.current||!source||!ready)return;
  let draft:AppointmentDraft;
  try{draft=pending??createAppointmentDraft({requestId:crypto.randomUUID(),source,date,note,scopes,allowedScopes,schoolDate,confirmed,existing,retract});}
  catch(e){setError(e instanceof Error?e.message:"Review the appointment.");return;}
  sending.current=true;setBusy(true);setPending(draft);setError("");setNotice("");
  try{const saved=await onSubmit(draft);if(!mounted.current)return;
   setExisting(saved);setDate(saved.date);setScopeIds(saved.scopes.map(s=>`${s.classId}:${s.dojoId}`));setPending(null);setNote("");setConfirmed(false);setRetract(false);
   setNotice(saved.retracted?"Appointment post withdrawn. Its history is retained.":"Appointment post saved.");
  }catch{if(mounted.current)setError("The save could not be confirmed. Retry the same request, or check its saved status before editing.");}
  finally{sending.current=false;if(mounted.current)setBusy(false);}
 }
 async function reconcile(){
  if(!source||sending.current)return;sending.current=true;setBusy(true);setError("");
  try{const saved=await loadPublication(source);if(!mounted.current)return;
   setExisting(saved);setDate(saved?.date??date);if(saved)setScopeIds(saved.scopes.map(s=>`${s.classId}:${s.dojoId}`));
   setPending(null);setNote("");setConfirmed(false);setRetract(false);setReady(true);
   setNotice(saved?"Saved status loaded. Review it before making another change.":"No published post was found. Review the details before submitting.");
  }catch{if(mounted.current)setError("Saved status could not be checked. Your original request is retained for retry.");}
  finally{sending.current=false;if(mounted.current)setBusy(false);}
 }
 return <section className="space-y-4 rounded-xl border border-neutral-800 p-4" aria-labelledby={`${label}-title`}>
  <h3 id={`${label}-title`} className="font-semibold">Instructor appointment</h3>
  <p className="text-sm text-neutral-400">Publish a recorded appointment to selected dojo walls. This does not appoint an instructor or enroll a member.</p>
  <fieldset disabled={busy||!!pending} className="space-y-3">
   <label className="block" htmlFor={`${label}-class`}>Class</label>
   <select id={`${label}-class`} className={field} value={classId} onChange={e=>{clearSelection();setClassId(e.target.value);setScopeIds([]);}}><option value="">Choose a class</option>{classes.map(c=><option key={c.id} value={c.id}>{c.name}</option>)}</select>
   <fieldset className="space-y-2"><legend>Post on these dojo walls</legend>{allowedScopes.filter(s=>s.classId===classId).map(s=><label key={s.id} className="flex gap-2"><input type="checkbox" checked={scopeIds.includes(s.id)} onChange={e=>changeScope(s.id,e.target.checked)}/>{s.dojoName}</label>)}</fieldset>
   <label className="block" htmlFor={`${label}-search`}>Find instructor by name or JS ID</label>
   <div className="flex gap-2"><input id={`${label}-search`} className={field} maxLength={100} value={search} onChange={e=>{clearSelection();setSearch(e.target.value);}} onKeyDown={e=>{if(e.key==="Enter"){e.preventDefault();void find();}}}/><button type="button" className={button} disabled={!scopes.length||loading} onClick={()=>void find()}>Search</button></div>
   {loading&&<p role="status">Checking appointments…</p>}
   {page&&!loading&&<div className="space-y-2">{!page.items.length&&<p>No recorded appointments found.</p>}{page.items.map(item=><button key={item.id} type="button" aria-pressed={source?.id===item.id} className={`${button} block w-full text-left`} onClick={()=>void select(item)}>{item.memberName} · {item.jsId}<span className="block text-xs text-neutral-400">Recorded {new Date(item.recordedAt).toLocaleString("en-GB",{timeZone:"Asia/Jakarta"})} (Jakarta). {item.currentlyAppointed?"Currently appointed.":"Historical appointment."}</span></button>)}{page.nextCursor&&<button type="button" className={button} onClick={()=>void find(page.nextCursor)}>Next appointments</button>}</div>}
  </fieldset>
  {source&&ready&&<form onSubmit={submit} className="space-y-3">
   <p className="rounded-lg border border-neutral-700 p-3">{source.memberName} was appointed as an instructor for {source.className}.</p>
   {existing&&<p className="text-sm">{existing.retracted?"Withdrawn post":"Published post"} · revision {existing.revision}. Changes keep the same post and its history.</p>}
   <fieldset disabled={busy||!!pending} className="space-y-3">
    <label className="block" htmlFor={`${label}-date`}>Original appointment date</label><input id={`${label}-date`} className={field} type="date" min="0001-01-01" max={schoolDate} required value={date} onChange={e=>{setDate(e.target.value);setConfirmed(false);}}/>
    <p className="text-xs text-neutral-400">The recorded timestamp is not the appointment date. Confirm the date from the original record.</p>
    <label className="block" htmlFor={`${label}-note`}>Private source note</label><input id={`${label}-note`} className={field} required maxLength={1000} value={note} onChange={e=>setNote(e.target.value)}/>
    <p className="text-xs text-neutral-400">Briefly identify the record supporting this date or correction. This note is not displayed on the wall.</p>
    <label className="flex gap-2"><input type="checkbox" required checked={confirmed} onChange={e=>setConfirmed(e.target.checked)}/>I checked the original date and selected dojo walls.</label>
    {existing&&!existing.retracted&&<label className="flex gap-2"><input type="checkbox" checked={retract} onChange={e=>setRetract(e.target.checked)}/>Withdraw this post from the walls</label>}
   </fieldset>
   <button className={button} disabled={busy||(!pending&&(!confirmed||!date||!note.trim()))} type="submit">{busy?"Saving…":pending?"Retry same request":retract?"Withdraw appointment post":existing?.retracted?"Restore appointment post":existing?"Save correction":"Publish appointment"}</button>
   {pending&&!busy&&<button type="button" className={`${button} ml-2`} onClick={()=>void reconcile()}>Check saved status</button>}
  </form>}
  {error&&<p role="alert" className="text-sm text-red-300">{error}</p>}{notice&&<p role="status" className="text-sm text-green-300">{notice}</p>}
 </section>;
}
