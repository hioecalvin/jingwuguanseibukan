"use client";
import {useEffect,useMemo,useState} from "react";
import Link from "next/link";
import {createClient} from "@/lib/supabase/client";
import ClassLogo from "@/components/class-logo";
import MartialArtLink from "@/components/martial-art-link";
import {useMyClasses} from "@/components/use-my-classes";
export default function ClassCatalog({enrolledOnly=false}:{enrolledOnly?:boolean}) {
 const client=useMemo(()=>createClient(),[]),own=useMyClasses(enrolledOnly);
 const [rows,setRows]=useState<{id:string;name:string}[]|null>(null),[error,setError]=useState(""),[retry,setRetry]=useState(0);
 useEffect(()=>{if(enrolledOnly)return;let live=true;void(async()=>{setRows(null);setError("");try{const result=await client.from("classes").select("id,name").eq("is_active",true).order("name");if(result.error)throw Error("Unavailable");if(live)setRows(result.data??[]);}catch{if(live)setError("Classes could not be loaded.");}})();return()=>{live=false;};},[client,enrolledOnly,retry]);
 const classes=enrolledOnly?own.classes:rows,problem=enrolledOnly?own.error:error;
 return <main className="mx-auto max-w-4xl space-y-5"><h1 className="text-3xl font-bold">{enrolledOnly?"myClass":"Class Enrollment"}</h1><p className="text-neutral-400">Read about each martial art, its dojos, instructors and schedules.</p>
 {problem?<div><p role="alert">{problem}</p><button className="min-h-11 underline" onClick={()=>enrolledOnly?own.retry():setRetry(n=>n+1)}>Retry classes</button></div>:classes===null?<p role="status">Loading classes…</p>:<div className="grid gap-3 sm:grid-cols-2">{classes.map(c=><article key={c.id} className="space-y-2 rounded-xl border border-neutral-700 p-4"><h2 className="flex items-center gap-3 text-xl font-semibold"><ClassLogo name={c.name}/>{c.name}</h2><MartialArtLink id={c.id} name={c.name}/>{enrolledOnly&&<div className="flex flex-wrap gap-4 text-sm text-sky-300"><Link className="min-h-11 py-2 underline" href={`/my-class/${c.id}/timeline`}>Class Wall</Link><Link className="min-h-11 py-2 underline" href={`/my-class/${c.id}/dictionary`}>Dictionary</Link></div>}</article>)}{classes.length===0&&<p>No classes available.</p>}</div>}
 {enrolledOnly&&<Link className="inline-flex min-h-11 items-center text-sky-300 underline" href="/class-enrollment">Explore other classes</Link>}</main>;
}
