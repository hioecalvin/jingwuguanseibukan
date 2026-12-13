"use client";
import {useEffect,useMemo,useRef,useState,type FormEvent} from "react";
import Link from "next/link";
import {createClient} from "@/lib/supabase/client";
import {parseClassContext,type ClassLearningContext} from "@/lib/class-learning";
import type {DojoContact} from "@/lib/dojo-contact";
import ClassLogo from "@/components/class-logo";
import ScheduleInstructor from "@/components/schedule-instructor";
import DojoContactDetails from "@/components/dojo-contact-details";
import MartialArtAboutActions from "@/components/martial-art-about-actions";
import ClassEnrollmentPanel from "@/components/class-enrollment-panel";
type Schedule={schedule_id:string;class_id:string;dojo_id:string;day_of_week:number;start_time:string;finish_time:string;venue:string|null;notes:string|null;instructor_name:string|null;instructor_rank:string|null;instructor_whatsapp:string|null};
const days=["Sunday","Monday","Tuesday","Wednesday","Thursday","Friday","Saturday"];
export default function ClassAboutPage({classId,enroll=false}:{classId:string;enroll?:boolean}){
 const client=useMemo(()=>createClient(),[]),[context,setContext]=useState<ClassLearningContext|null>(null),[dojos,setDojos]=useState<DojoContact[]>([]),[schedules,setSchedules]=useState<Schedule[]>([]),[available,setAvailable]=useState(false),[error,setError]=useState(""),[retry,setRetry]=useState(0),[draft,setDraft]=useState<string|null>(null),[saving,setSaving]=useState(false),[saveError,setSaveError]=useState("");
 const writing=useRef(false);
 useEffect(()=>{let live=true;setContext(null);setError("");setDraft(null);setAvailable(false);void(async()=>{try{
  const results=await Promise.all([client.rpc("get_class_learning_context",{target_class:classId}),client.rpc("get_dojo_contact_details"),client.rpc("get_regular_schedules_with_whatsapp",{include_inactive:false}).eq("class_id",classId),client.rpc("get_my_available_class_enrollments")]);
  if(results.some(r=>r.error))throw Error("Unavailable");
  const info=parseClassContext(results[0].data,classId);if(!live)return;
  setDojos(((results[1].data??[]) as DojoContact[]).filter(d=>d.class_id===classId&&d.active));
  setSchedules(((results[2].data??[]) as Schedule[]).filter(s=>s.class_id===classId).sort((a,b)=>(a.day_of_week+6)%7-(b.day_of_week+6)%7||a.start_time.localeCompare(b.start_time)));
  setAvailable(((results[3].data??[]) as {class_id:string}[]).some(c=>c.class_id===classId));setContext(info);
 }catch{if(live)setError("Class information could not be loaded. Please retry.");}})();return()=>{live=false;};},[client,classId,retry]);
 async function save(event:FormEvent){event.preventDefault();if(!context||draft===null||writing.current)return;writing.current=true;setSaving(true);setSaveError("");try{const result=await client.rpc("save_class_description",{target_class:classId,expected_revision:context.revision,new_description:draft});if(result.error)throw Error("Unavailable");setRetry(v=>v+1);}catch{setSaveError("Description could not be saved. Reload the page before retrying if another administrator has updated it.");}finally{writing.current=false;setSaving(false);}}
 if(error)return <div><p role="alert">{error}</p><button className="min-h-11 underline" onClick={()=>setRetry(v=>v+1)}>Retry class information</button></div>;
 if(!context)return <p role="status">Loading class information…</p>;
 return <main className="mx-auto max-w-4xl space-y-6"><header><h1 className="flex items-center gap-3 text-3xl font-bold"><ClassLogo name={context.name}/>About {context.name}</h1>{!context.active&&<p className="mt-2 text-neutral-400">Inactive class</p>}</header>
 <section aria-label="Class description" className="space-y-3"><h2 className="text-lg font-semibold">About this martial art</h2><p className="whitespace-pre-wrap break-words text-neutral-300">{context.description||"The class description has not been added yet."}</p>
 {context.can_manage&&draft===null&&<button className="min-h-11 rounded border px-3" onClick={()=>{setDraft(context.description);setSaveError("");}}>Edit class description</button>}
 {context.can_manage&&<Link href={`/my-class/${classId}/dictionary`} className="ml-3 inline-flex min-h-11 items-center text-sky-300 underline">Manage dictionary</Link>}
 {draft!==null&&<form onSubmit={save} className="space-y-2"><label className="block">Class description<textarea value={draft} maxLength={12000} disabled={saving} onChange={e=>setDraft(e.target.value)} rows={8} className="mt-2 block w-full rounded border border-neutral-700 bg-neutral-950 p-3"/></label><div className="flex gap-3"><button disabled={saving} className="min-h-11 rounded border px-3">Save description</button><button type="button" disabled={saving} onClick={()=>setDraft(null)} className="min-h-11 px-3">Cancel</button></div>{saveError&&<p role="alert">{saveError}</p>}</form>}
 </section>
 <section aria-label="Dojos and schedules" className="space-y-4"><h2 className="text-lg font-semibold">Dojos, schedules and instructors</h2>{dojos.map(dojo=><article key={dojo.dojo_id} className="space-y-3 rounded-xl border border-neutral-700 p-4"><h3 className="text-xl font-semibold">{dojo.dojo_name}</h3><DojoContactDetails dojoId={dojo.dojo_id} initialContact={dojo}/><ul className="space-y-3">{schedules.filter(s=>s.dojo_id===dojo.dojo_id).map(s=><li key={s.schedule_id} className="space-y-2 rounded-lg bg-neutral-900 p-3"><p className="font-medium">{days[s.day_of_week]} · {s.start_time.slice(0,5)}–{s.finish_time.slice(0,5)}</p><ScheduleInstructor name={s.instructor_name} rank={s.instructor_rank} whatsapp={s.instructor_whatsapp}/>{s.venue&&<p className="text-sm">Venue: {s.venue}</p>}{s.notes&&<p className="whitespace-pre-wrap text-sm text-neutral-400">{s.notes}</p>}</li>)}</ul>{!schedules.some(s=>s.dojo_id===dojo.dojo_id)&&<p className="text-sm text-neutral-400">No regular schedules published yet.</p>}</article>)}{!dojos.length&&<p>No active dojos listed for this class.</p>}</section>
 {enroll&&available&&!context.enrolled?<ClassEnrollmentPanel key={classId} targetClassId={classId}/>:<MartialArtAboutActions classId={classId} enrolled={context.enrolled} enrollmentAvailable={available}/>}
 </main>;
}
