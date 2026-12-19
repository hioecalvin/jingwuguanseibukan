"use client";
import {ActivityHeading,ActivityTime,ActivityUpdates,activityVersion} from "@/components/wall-activity";
import {useEffect,useMemo,useRef,useState} from "react";
import {createClient} from "@/lib/supabase/client";
import {appendFeedItems,parseCommunityFeed,type FeedCursor,type FeedPage} from "@/lib/community-feed";
import {parseWallPost} from "@/lib/member-wall";
import WallPostCard from "@/components/wall-post-card";

/** Server resolves a reviewed shared wall from an actual dojo UUID. */
export default function CommunityFeedPanel({dojoId,onWallName}:{dojoId?:string;onWallName?:(name:string|null)=>void}){
 const client=useMemo(()=>createClient(),[]);
 const [page,setPage]=useState<FeedPage|null>(null),[error,setError]=useState("");
 const [loading,setLoading]=useState(true),[moreBusy,setMoreBusy]=useState(false),[reload,setReload]=useState(0);
 const generation=useRef(0),paging=useRef(false);
 const title=dojoId?"Dojo wall":"Home Feed";
 async function fetchPage(cursor:FeedCursor|null){
  const result=dojoId
   ?await client.rpc("get_dojo_wall_page",{target_dojo:dojoId,page_size:25,...(cursor&&"event_date" in cursor?{before_date:cursor.event_date,before_id:cursor.id}:{})})
   :await client.rpc("get_community_home_feed",{page_size:25,...(cursor&&"sort_key" in cursor?{before_sort:cursor.sort_key,before_id:cursor.id}:{})});
  if(result.error)throw new Error("Unavailable");
  return parseCommunityFeed(result.data,!!dojoId);
 }
 useEffect(()=>{
  const request=++generation.current;setPage(null);setLoading(true);setError("");paging.current=false;setMoreBusy(false);
  void fetchPage(null).then(value=>{if(generation.current===request){setPage(value);onWallName?.(value.wall_name??null);}}).catch(()=>{if(generation.current===request)setError("Posts could not be loaded. Please try again.");}).finally(()=>{if(generation.current===request)setLoading(false);});
  return ()=>{generation.current=request+1;};
  // fetchPage uses only this client and the keyed dojo identity.
  // eslint-disable-next-line react-hooks/exhaustive-deps
 },[client,dojoId,reload,onWallName]);
 async function more(){
  if(!page?.next_cursor||paging.current)return;
  const request=generation.current,cursor=page.next_cursor;paging.current=true;setMoreBusy(true);setError("");
  try{
   const next=await fetchPage(cursor);if(request!==generation.current)return;
   if(next.next_cursor&&JSON.stringify(next.next_cursor)===JSON.stringify(cursor))throw new Error("Stalled cursor");
   setPage(current=>current?{...current,items:appendFeedItems(current.items,next.items),next_cursor:next.next_cursor}:current);
  }catch{if(request===generation.current)setError("More posts could not be loaded. Please try again.");}
  finally{if(request===generation.current){paging.current=false;setMoreBusy(false);}}
 }
 async function updatePost(postId:string,liked?:boolean){
  const request=generation.current;
  const result=liked===undefined?await client.rpc("get_wall_post",{target_post:postId}):await client.rpc("set_wall_like",{target_post:postId,liked});
  if(request!==generation.current)return;
  if(result.error)throw new Error("Unavailable");
  const post=result.data?parseWallPost(result.data):null;
  if(post&&post.id!==postId)throw new Error("Wrong post");
  setPage(current=>current?{...current,items:!post||(!dojoId&&post.historical)?current.items.filter(item=>item.id!==postId):current.items.map(item=>item.id===postId?{kind:"wall",id:postId,post}:item)}:current);
 }
 return <section aria-label={title} aria-busy={loading} className="space-y-3 rounded-xl border border-neutral-700 p-4">
  <h2 className="text-lg font-semibold">{page?.wall_name?`${page.wall_name} wall`:title}</h2>
  <p className="text-sm text-neutral-400">{dojoId?(page?.wall_name?"One shared wall across these dojos and classes. Posts visible to you appear once.":"Events and updates for this class at this dojo."):"Announcements and shared events visible to you."}</p>
  {loading&&<p role="status">Loading posts…</p>}
  {!loading&&page&&<ActivityUpdates scope={dojoId??"home"} current={activityVersion(page.items)} busy={moreBusy}
   read={async()=>activityVersion((await fetchPage(null)).items)} refresh={()=>setReload(n=>n+1)}/>}
  {!loading&&page?.items.map(item=>item.kind==="wall"?<WallPostCard key={item.id} post={item.post} onLike={desired=>updatePost(item.id,desired)} onRefresh={()=>updatePost(item.id)}/>:<article key={item.id} aria-label={item.title} className="rounded-xl border border-white/20 p-3">
   <ActivityHeading type="announcement"><p className="text-xs font-semibold text-violet-300">Announcement</p>
    <h3 className="font-semibold">{item.title}</h3><ActivityTime value={item.created_at}/></ActivityHeading><p className="mt-3 whitespace-pre-wrap break-words text-sm">{item.description}</p>
  </article>)}
  {!loading&&page&&!page.items.length&&<p>No posts are available yet.</p>}
  {error&&<div><p role="alert">{error}</p>{!page&&<button type="button" className="mt-2 rounded border px-3 py-2" onClick={()=>setReload(value=>value+1)}>Retry posts</button>}</div>}
  {!loading&&page?.next_cursor&&<button type="button" disabled={moreBusy} className="rounded border px-3 py-2" onClick={()=>void more()}>{moreBusy?"Loading…":"Load more posts"}</button>}
 </section>;
}
