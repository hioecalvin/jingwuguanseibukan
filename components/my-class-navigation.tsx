"use client";
import Link from "next/link";
import {useId,useState} from "react";
import {useMyClasses} from "@/components/use-my-classes";
import ClassLogo from "@/components/class-logo";
export default function MyClassNavigation({pathname,onNavigate}:{pathname:string;onNavigate?:()=>void}){
 const control=useId(),active=pathname.startsWith("/my-class"),[open,setOpen]=useState(active),[selected,setSelected]=useState(pathname.split("/")[2]??"");
 const {classes,error,retry}=useMyClasses(open);
 return <div><button type="button" aria-expanded={open} aria-controls={control} onClick={()=>setOpen(v=>!v)} className={`flex min-h-11 w-full items-center justify-between rounded-md px-3 py-2 text-left text-sm ${active?"font-medium text-white":"text-neutral-300"} hover:bg-neutral-900`}>myClass<span aria-hidden="true">{open?"−":"+"}</span></button>
 <div id={control} hidden={!open} className="ml-3 border-l border-neutral-800 pl-2"><Link href="/my-class" onClick={onNavigate} className="block min-h-11 px-3 py-2 text-sm text-sky-300">All my classes</Link>
 {open&&!classes&&!error&&<p role="status" className="px-3 py-2 text-xs text-neutral-400">Loading classes…</p>}{error&&<div className="p-2"><p role="alert" className="text-xs">{error}</p><button type="button" onClick={retry} className="min-h-11 text-sm underline">Retry classes</button></div>}
 {classes?.map(c=><div key={c.id}><button type="button" aria-expanded={selected===c.id} aria-controls={control+c.id} onClick={()=>setSelected(v=>v===c.id?"":c.id)} className="flex min-h-11 w-full items-center gap-2 px-3 py-2 text-left text-sm text-neutral-200"><ClassLogo name={c.name} compact/><span className="flex-1">{c.name}</span><span aria-hidden="true">{selected===c.id?"−":"+"}</span></button><div id={control+c.id} hidden={selected!==c.id} className="ml-3 border-l border-neutral-800 pl-2">{([['timeline','Class Wall'],['dictionary','Dictionary'],['about','About']] as const).map(([path,label])=><Link key={path} href={`/my-class/${c.id}/${path}`} onClick={onNavigate} aria-current={pathname===`/my-class/${c.id}/${path}`?"page":undefined} className="block min-h-11 rounded-md px-3 py-2 text-sm text-sky-300 hover:bg-neutral-900">{label}</Link>)}</div></div>)}
 {classes?.length===0&&<p className="px-3 py-2 text-xs text-neutral-400">No enrolled classes yet.</p>}
 <Link href="/class-enrollment" onClick={onNavigate} className="block min-h-11 px-3 py-2 text-sm text-sky-300">Class Enrollment</Link></div></div>;
}
