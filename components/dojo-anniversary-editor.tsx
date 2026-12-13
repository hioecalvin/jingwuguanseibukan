"use client";
import {useEffect, useId, useMemo, useRef, useState, type FormEvent} from "react";
import {createClient} from "@/lib/supabase/client";
import {formatDate} from "@/lib/format-date";
import {rankCalendarDate} from "@/lib/rank-duration";

type Details = {source_id:string|null; established_date:string|null; evidence_reference:string|null; version:number; scopes:{dojo_id:string;dojo_name:string;class_name:string}[]};
export default function DojoAnniversaryEditor({dojoIds}:{dojoIds:string[]}) {
 const client=useMemo(()=>createClient(),[]);
 const scopeKey=[...dojoIds].sort().join(',');
 const targets=useMemo(()=>scopeKey.split(','),[scopeKey]);
 const id=useId();
 const saving=useRef(false);
 const [details,setDetails]=useState<Details|null>(null);
 const [draft,setDraft]=useState<{date:string;reference:string}|null>(null);
 const [busy,setBusy]=useState(true);
 const [error,setError]=useState('');
 const [notice,setNotice]=useState('');
 const [reload,setReload]=useState(0);
 const [stale,setStale]=useState(false);
 useEffect(()=>{
  let active=true;
  async function load(){
   setBusy(true);setError('');setDetails(null);
   try {
    const result=await client.rpc('get_dojo_anniversary_details',{target_dojos:targets});
    if(!active)return;
    if(result.error||!result.data)throw new Error();
    setDetails(result.data as Details);setDraft(null);setStale(false);
   }catch{if(active)setError('The dojo establishment date could not be loaded. Reload to try again.');}
   finally{if(active)setBusy(false);}
  }
  void load();return()=>{active=false;};
 },[client,targets,reload]);
 async function save(event:FormEvent){
  event.preventDefault();if(!draft||!details||saving.current||stale)return;
  saving.current=true;setBusy(true);setError('');setNotice('');
  try{
   const result=await client.rpc('save_dojo_anniversary_details',{
    target_dojos:targets,expected_source_id:details.source_id,expected_version:details.version,
    reviewed_scopes:details.scopes,original_date:draft.date,evidence_reference:draft.reference.trim(),
   });
   if(result.error||!result.data)throw new Error();
   setDetails(result.data as Details);setDraft(null);setNotice('Dojo establishment date saved.');
  }catch{
   setStale(true);setError('Saving could not be confirmed. Your edits are retained. Reload the saved date before trying again.');
  }finally{saving.current=false;setBusy(false);}
 }
 return <section aria-label="Dojo anniversary" className="mt-4 space-y-3 border-t border-neutral-700 pt-3 text-sm">
  <h3 className="font-semibold">Dojo birthday / anniversary</h3>
  <p className="text-neutral-400">Use the original establishment date. This date is shared by the classes listed below.</p>
  <p role="status">{busy?'Loading…':notice}</p>
  {error&&<p role="alert" className="text-red-300">{error}</p>}
  {details&&<ul className="flex flex-wrap gap-2">{details.scopes.map(scope=><li key={scope.dojo_id} className="rounded border border-neutral-700 px-2 py-1">{scope.dojo_name} · {scope.class_name}</li>)}</ul>}
  {details&&!draft&&<>
   <p>Established: <strong>{details.established_date?formatDate(details.established_date):'Not recorded'}</strong></p>
   <button type="button" disabled={busy} onClick={()=>{setDraft({date:details.established_date??'',reference:details.evidence_reference??''});setNotice('');}}
    className="min-h-11 rounded border border-neutral-600 px-3">Edit dojo establishment date</button>
  </>}
  {draft&&<form onSubmit={save} className="space-y-3">
   <label className="block" htmlFor={id+'-date'}>Establishment date<input id={id+'-date'} type="date" required min="0001-01-01" max={rankCalendarDate()} value={draft.date} disabled={busy||stale} onChange={event=>setDraft({...draft,date:event.target.value})} className="mt-1 block min-h-11 w-full rounded border border-neutral-600 bg-neutral-950 px-3"/></label>
   <label className="block" htmlFor={id+'-reference'}>Date source or confirmation<input id={id+'-reference'} required maxLength={2048} value={draft.reference} disabled={busy||stale} onChange={event=>setDraft({...draft,reference:event.target.value})} placeholder="For example, founding record or confirmation from the dojo head" className="mt-1 block min-h-11 w-full rounded border border-neutral-600 bg-neutral-950 px-3"/></label>
   <p className="text-neutral-400">Saving records the date only. It does not publish a post or send a message.</p>
   <div className="flex flex-wrap gap-3"><button disabled={busy||stale||!draft.reference.trim()} className="min-h-11 rounded bg-cyan-300 px-4 text-black disabled:opacity-50">Save establishment date</button>
    <button type="button" disabled={busy} onClick={()=>setDraft(null)} className="min-h-11 rounded border border-neutral-600 px-3">Cancel</button></div>
  </form>}
  {error&&<button type="button" disabled={busy} onClick={()=>setReload(value=>value+1)} className="min-h-11 text-sky-300 underline">Reload saved establishment date</button>}
 </section>;
}
