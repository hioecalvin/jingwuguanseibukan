"use client";
import Link from "next/link";
import {useEffect,useMemo,useRef,useState} from "react";
import {createClient} from "@/lib/supabase/client";
import {parseClassTimeline,parseEnrolledClasses,type ClassTimelineCursor} from "@/lib/my-class";
import {parseWallPost} from "@/lib/member-wall";
import WallPostCard from "@/components/wall-post-card";
import ClassLogo from "@/components/class-logo";
export default function ClassTimeline({classId}:{classId:string}){
 const client=useMemo(()=>createClient(),[]),[name,setName]=useState(""),[page,setPage]=useState<ReturnType<typeof parseClassTimeline>|null>(null),[error,setError]=useState(""),[retry,setRetry]=useState(0),[busy,setBusy]=useState(false);
 const generation=useRef(0),paging=useRef(false);
 async function fetchPage(cursor:ClassTimelineCursor|null){const r=await client.rpc("get_my_class_timeline",{target_class:classId,page_size:25,...(cursor?{before_id:cursor.id,before_kind:cursor.kind,before_sort:cursor.sort_key}:{})});if(r.error)throw Error("Unavailable");return parseClassTimeline(r.data);}
 useEffect(()=>{const request=++generation.current;setPage(null);setName("");setError("");paging.current=false;setBusy(false);void(async()=>{try{const own=await client.rpc("get_my_enrolled_classes");if(own.error)throw Error("Unavailable");const selected=parseEnrolledClasses(own.data).find(c=>c.id===classId);if(!selected)throw Error("Not enrolled");const result=await fetchPage(null);if(generation.current===request){setName(selected.name);setPage(result);}}catch{if(generation.current===request)setError("This class timeline could not be loaded. Check your enrollment or retry.");}})();return()=>{generation.current=request+1;};
 // fetchPage captures only the client and keyed class.
 // eslint-disable-next-line react-hooks/exhaustive-deps
 },[client,classId,retry]);
 async function more(){if(!page?.next_cursor||paging.current)return;const request=generation.current,cursor=page.next_cursor;paging.current=true;setBusy(true);try{const result=await fetchPage(cursor);if(JSON.stringify(result.next_cursor)===JSON.stringify(cursor))throw Error("Stalled cursor");if(request===generation.current)setPage(current=>current?{...result,items:[...new Map([...current.items,...result.items].map(i=>[i.kind+':'+i.id,i])).values()]}:result);}catch{if(request===generation.current)setError("More timeline entries could not be loaded.");}finally{if(request===generation.current){paging.current=false;setBusy(false);}}}
 async function refreshPost(id:string,liked?:boolean){const request=generation.current;const result=liked===undefined?await client.rpc("get_wall_post",{target_post:id}):await client.rpc("set_wall_like",{target_post:id,liked});if(result.error)throw Error("Unavailable");if(request!==generation.current)return;const post=result.data?parseWallPost(result.data):null;if(post&&post.id!==id)throw Error("Wrong post");setPage(current=>current?{...current,items:current.items.flatMap(i=>i.kind==='wall'&&i.id===id?(post?[{...i,post}]:[]):[i])}:current);}
 return <main className="mx-auto max-w-4xl space-y-4"><h1 className="flex items-center gap-3 text-3xl font-bold">{name&&<ClassLogo name={name}/>} {name||'Class'} Timeline</h1><p className="text-neutral-400">Events, announcements and wall updates, including historical events visible to you.</p><Link href={`/my-class/${classId}/about`} className="inline-flex min-h-11 items-center text-sky-300 underline">About this martial art</Link>
 {error&&<div><p role="alert">{error}</p><button className="min-h-11 underline" onClick={()=>setRetry(n=>n+1)}>Retry timeline</button></div>}{!page&&!error&&<p role="status">Loading timeline…</p>}
 {page?.items.map(item=>item.kind==='wall'?<WallPostCard key={'wall:'+item.id} post={item.post} onLike={liked=>refreshPost(item.id,liked)} onRefresh={()=>refreshPost(item.id)}/>:<article key={item.kind+':'+item.id} className="space-y-2 rounded-xl border border-neutral-700 p-4"><p className="text-xs capitalize text-neutral-400">{item.kind}</p><h2 className="text-xl font-semibold">{item.title}</h2>{item.event_date&&<p>{item.event_date}{item.event_time?` · ${item.event_time.slice(0,5)}`:''}</p>}<p className="whitespace-pre-wrap break-words">{item.description}</p>{item.location&&<p>{item.location}</p>}</article>)}
 {page&&!page.items.length&&<p>No timeline entries available yet.</p>}{page?.next_cursor&&<button disabled={busy} className="min-h-11 rounded border px-4" onClick={()=>void more()}>Load more</button>}</main>;
}
