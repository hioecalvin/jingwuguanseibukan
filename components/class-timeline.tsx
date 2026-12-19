"use client";
import {ActivityHeading,ActivityTime,ActivityUpdates,activityVersion} from "@/components/wall-activity";
import Link from "next/link";
import {useCallback,useEffect,useMemo,useRef,useState} from "react";
import {createClient} from "@/lib/supabase/client";
import {parseClassTimeline,parseEnrolledClasses,type ClassTimelineCursor,type ClassTimelineItem} from "@/lib/my-class";
import {parseWallPost} from "@/lib/member-wall";
import WallPostCard from "@/components/wall-post-card";
import ClassLogo from "@/components/class-logo";

const filters = {all:"All",enrollment:"Enrollments",past:"Past events",updates:"Posts"};
type Filter = keyof typeof filters;
type Page = ReturnType<typeof parseClassTimeline>;
type Scope = {classId:string;dojoId?:never;onWallName?:never} |
 {dojoId:string;classId?:never;onWallName:(name:string|null)=>void};
const month = new Intl.DateTimeFormat("en-GB",{month:"long",year:"numeric",timeZone:"UTC"});
const day = new Intl.DateTimeFormat("en-GB",{day:"numeric",month:"short",timeZone:"UTC"});
const key = (item: ClassTimelineItem) => item.kind+":"+item.id;
const empty = {all:"No timeline entries yet.",past:"No past events yet.",enrollment:"No recorded enrollments to show.",updates:"No posts yet."};

function RecordCard({item}:{item:Exclude<ClassTimelineItem,{kind:"wall"}>}) {
 const label = item.kind==="enrollment"?"Enrollment":item.kind==="announcement"?"Announcement":
  item.state==="past"?"Past event":item.state==="ongoing"?"In progress":"Upcoming event";
 return <article aria-label={item.title} className="rounded-xl border border-white/10 bg-neutral-900 p-3 [overflow-wrap:anywhere] sm:p-4">
  <ActivityHeading type={item.kind}>
  <p className={item.state==="ongoing"?"text-xs font-semibold text-emerald-300":"text-xs font-medium text-sky-300"}>{item.state==="ongoing"&&<span aria-hidden className="mr-2 inline-block size-2 rounded-full bg-emerald-400"/>}{label}{item.kind==="event"&&item.art?" · "+item.art:""}</p>
  <h3 className="mt-1 font-semibold">{item.title}</h3>
  {item.kind==="announcement"&&<ActivityTime value={item.sort_key+"+07:00"}/>}
  {item.event_time&&<p className="mt-1 text-sm text-neutral-300">{item.event_time.slice(0,5)} WIB</p>}
  </ActivityHeading>
  {item.description&&<p className="mt-1 whitespace-pre-wrap text-sm text-neutral-300">{item.description}</p>}
  {item.location&&<p className="mt-2 text-xs text-neutral-400">{item.location}</p>}
 </article>;
}

export function WallTimeline({classId,dojoId,onWallName}:Scope){
 const client=useMemo(()=>createClient(),[]);
 const [name,setName]=useState("");
 const [filter,setFilter]=useState<Filter>("all");
 const [page,setPage]=useState<Page|null>(null);
 const [error,setError]=useState("");
 const [retry,setRetry]=useState(0);
 const [busy,setBusy]=useState(false);
 const generation=useRef(0),paging=useRef(false);
 const fetchPage=useCallback(async(cursor:ClassTimelineCursor|null)=>{
  const r=await client.rpc("get_wall_timeline",{
   ...(dojoId?{target_dojo:dojoId}:{target_class:classId}),page_size:25,filter_kind:filter,
   ...(cursor?{before_id:cursor.id,before_kind:cursor.kind,before_sort:cursor.sort_key}:{})
  });
  if(r.error)throw Error("Unavailable");
  return parseClassTimeline(r.data);
 },[client,classId,dojoId,filter]);

 useEffect(()=>{
  const request=++generation.current;
  setPage(null);setError("");paging.current=false;setBusy(false);
  void (async()=>{
   try{
    if(classId){
     const own=await client.rpc("get_my_enrolled_classes");
     if(own.error)throw Error("Unavailable");
     const selected=parseEnrolledClasses(own.data).find(c=>c.id===classId);
     if(!selected)throw Error("Not enrolled");
     if(request!==generation.current)return;
     setName(selected.name);
    }
    const result=await fetchPage(null);
    if(request!==generation.current)return;
    setPage(result);
    if(dojoId){setName(result.wall_name??"");onWallName?.(result.wall_name??null);}
   }catch{if(request===generation.current)setError("This timeline could not be loaded. Check your access or retry.");}
  })();
  return ()=>{generation.current=request+1;};
 },[client,classId,dojoId,retry,fetchPage,onWallName]);

 async function more(){
  if(!page?.next_cursor||paging.current)return;
  const request=generation.current,cursor=page.next_cursor;
  paging.current=true;setBusy(true);setError("");
  try{
   const result=await fetchPage(cursor);
   if(JSON.stringify(result.next_cursor)===JSON.stringify(cursor))throw Error("Stalled cursor");
   if(request===generation.current)setPage(current=>current?{...result,items:[...new Map([...current.items,...result.items].map(i=>[key(i),i])).values()]}:result);
  }catch{if(request===generation.current)setError("More timeline entries could not be loaded.");}
  finally{if(request===generation.current){paging.current=false;setBusy(false);}}
 }

 async function refreshPost(id:string,liked?:boolean){
  const request=generation.current;
  const result=liked===undefined?await client.rpc("get_wall_post",{target_post:id}):await client.rpc("set_wall_like",{target_post:id,liked});
  if(result.error)throw Error("Unavailable");
  if(request!==generation.current)return;
  const post=result.data?parseWallPost(result.data):null;
  if(post&&post.id!==id)throw Error("Wrong post");
  setPage(current=>current?{...current,items:current.items.flatMap(i=>i.kind==='wall'&&i.id===id?(post?[{...i,post}]:[]):[i])}:current);
 }

 return <section aria-label={dojoId?"Dojo wall":"Class wall"} className="min-w-0 space-y-4">
  {dojoId?<><h2 className="text-lg font-semibold">{name?name+" wall":"Dojo wall"}</h2><p className="text-sm text-neutral-400">{name?"One shared timeline for Chushin and Zhongxin. ":""}Class events show their listed venue.</p></>:
   <><h1 className="flex items-center gap-3 text-2xl font-bold">{name&&<ClassLogo name={name}/>} {name||"Class"} Timeline</h1>
    <Link href={`/my-class/${classId}/about`} className="inline-flex min-h-11 items-center text-sky-300 underline">About this martial art</Link></>}
  <div role="group" aria-label="Timeline filters" className="flex flex-wrap gap-1.5">
   {(Object.keys(filters) as Filter[]).map(f=><button key={f} type="button" aria-pressed={filter===f}
    className="min-h-11 rounded-full border border-neutral-700 px-3 text-sm text-neutral-300 aria-pressed:border-sky-300 aria-pressed:bg-sky-300 aria-pressed:text-neutral-950"
    onClick={()=>{if(filter!==f){setPage(null);setFilter(f);}}}>{filters[f]}</button>)}
  </div>
  {error&&<div><p role="alert">{error}</p>{!page&&<button className="min-h-11 underline" onClick={()=>setRetry(n=>n+1)}>Retry timeline</button>}</div>}
  {!page&&!error&&<p role="status">Loading timeline…</p>}
  {page&&<ActivityUpdates scope={(dojoId??classId)+filter} current={activityVersion(page.items)} busy={busy}
    read={async()=>activityVersion((await fetchPage(null)).items)} refresh={()=>setRetry(n=>n+1)}/>}
  {page&&page.items.length===0&&<p className="text-sm text-neutral-400">{empty[filter]}</p>}
  {page&&<ol>{page.items.map((item,index)=>{
   const stamp=item.sort_key.slice(0,10),date=new Date(stamp+"T00:00:00Z");
   const newMonth=index===0||page.items[index-1].sort_key.slice(0,7)!==stamp.slice(0,7);
   return <li key={key(item)}>
    {newMonth&&<h2 className="mb-3 mt-5 text-sm font-semibold tracking-wide text-neutral-200">{month.format(date)}</h2>}
    <div className="ml-1 border-l border-neutral-700 pb-4 pl-4">
     <div className="relative mb-1.5 flex items-center">
      <span aria-hidden className={"absolute -left-[21px] size-2.5 rounded-full ring-4 ring-neutral-950 "+(item.kind==="enrollment"?"bg-emerald-400":item.kind==="event"?"bg-amber-300":"bg-sky-400")}/>
      <time dateTime={stamp} className="text-xs font-medium text-neutral-300">{day.format(date)}</time>
     </div>
     {item.kind==="wall"?<WallPostCard post={item.post} onLike={liked=>refreshPost(item.id,liked)} onRefresh={()=>refreshPost(item.id)}/>:<RecordCard item={item}/>}
    </div>
   </li>;
  })}</ol>}
  {page?.next_cursor&&<button type="button" disabled={busy} className="min-h-11 rounded border border-neutral-600 px-4" onClick={()=>void more()}>{busy?"Loading…":"Load more"}</button>}
 </section>;
}
export default function ClassTimeline({classId}:{classId:string}){
 return <main className="mx-auto max-w-4xl space-y-4"><WallTimeline key={classId} classId={classId}/></main>;
}
