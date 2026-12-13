"use client";
import {useEffect,useMemo,useRef,useState} from "react";
import {createClient} from "@/lib/supabase/client";
import {appendWallPosts,parseMemberWall,parseWallPost,type MemberWall} from "@/lib/member-wall";
import {parseWallAppearance} from "@/lib/wall-appearance";
import MemberWallAppearance from "@/components/member-wall-appearance";
import MemberWallWallpaper from "@/components/member-wall-wallpaper";
import WallPostCard from "@/components/wall-post-card";


/** Parent keys by JS ID. Database readers remain authoritative for identity and scope. */
export default function MemberWallPanel({memberId}:{memberId:string}){
 const client=useMemo(()=>createClient(),[]);
 const [wall,setWall]=useState<MemberWall|null>(null);
 const [loading,setLoading]=useState(true),[error,setError]=useState(""),[unavailable,setUnavailable]=useState(false);
 const [refresh,setRefresh]=useState(0),[moreBusy,setMoreBusy]=useState(false);
 const sequence=useRef(0),paging=useRef(false);
 useEffect(()=>{
  const request=++sequence.current;let disposed=false;
  setLoading(true);setError("");setUnavailable(false);setWall(null);
  void (async()=>{
   try{
    const result=await client.rpc("get_member_wall_by_js_id",{target_js_id:memberId,page_size:25});
    if(disposed||request!==sequence.current)return;
    if(result.error)throw new Error("Unavailable");
    if(!result.data){setUnavailable(true);return;}
    setWall(parseMemberWall(result.data));
   }catch{if(!disposed&&request===sequence.current)setError("The wall could not be loaded. Please try again.");}
   finally{if(!disposed&&request===sequence.current)setLoading(false);}
  })();
  return ()=>{disposed=true;};
 },[client,memberId,refresh]);
 async function more(){
  if(!wall?.next_cursor||paging.current)return;
  paging.current=true;setMoreBusy(true);setError("");const request=sequence.current;
  try{
   const result=await client.rpc("get_member_wall_by_js_id",{target_js_id:memberId,page_size:25,before_date:wall.next_cursor.event_date,before_id:wall.next_cursor.id});
   if(request!==sequence.current)return;
   if(result.error)throw new Error("Unavailable");
   if(!result.data){setWall(null);setUnavailable(true);return;}
   const next=parseMemberWall(result.data);
   if(next.member_id!==wall.member_id)throw new Error("Wrong wall");
   setWall(current=>current?{...current,posts:appendWallPosts(current.posts,next.posts),next_cursor:next.next_cursor}:current);
  }catch{if(request===sequence.current)setError("More posts could not be loaded. Please try again.");}
  finally{paging.current=false;setMoreBusy(false);}
 }
 if(loading)return <section aria-label="Member wall" aria-busy="true" className="rounded-xl border border-neutral-800 p-4">Loading wall…</section>;
 if(unavailable)return <section aria-label="Member wall" className="rounded-xl border border-neutral-800 p-4">This wall is not available.</section>;
 if(!wall)return <section aria-label="Member wall" className="rounded-xl border border-neutral-800 p-4"><p role="alert">{error}</p><button className="mt-3 rounded border px-3 py-2" onClick={()=>setRefresh(value=>value+1)}>Retry wall</button></section>;
 return <MemberWallAppearance key={`${memberId}:${refresh}`} initial={wall.appearance} canEdit={wall.can_edit} onSave={async value=>{
  const result=await client.rpc("save_my_wall_appearance",{chosen_theme:value.theme,chosen_background:value.background,expected_version:value.version});
  if(result.error||!result.data)throw new Error("Unable to save");return parseWallAppearance(result.data);
 }}>
  <MemberWallWallpaper memberId={wall.member_id} initial={wall.wallpaper} canEdit={wall.can_edit}/>
  <h2 className="text-lg font-semibold">{wall.name}’s wall</h2>
  <p className="mt-1 text-sm opacity-80">Shared events and updates visible to you.</p>
  <div className="mt-4 space-y-3">{wall.posts.map(post=><WallPostCard key={post.id} post={post} onLike={async desired=>{
   const result=await client.rpc("set_wall_like",{target_post:post.id,liked:desired});
   if(result.error||!result.data)throw new Error("Unable to update");
   const updated=parseWallPost(result.data);if(updated.id!==post.id)throw new Error("Wrong post");
   setWall(current=>current?{...current,posts:current.posts.map(item=>item.id===updated.id?updated:item)}:current);
  }} onRefresh={async()=>{
   const result=await client.rpc("get_wall_post",{target_post:post.id});
   if(result.error)throw new Error("Unavailable");
   if(!result.data){setWall(current=>current?{...current,posts:current.posts.filter(item=>item.id!==post.id)}:current);return;}
   const updated=parseWallPost(result.data);if(updated.id!==post.id)throw new Error("Wrong post");
   setWall(current=>current?{...current,posts:current.posts.map(item=>item.id===post.id?updated:item)}:current);
  }}/>)}</div>
  {!wall.posts.length&&<p className="mt-4 text-sm">No wall posts are available yet.</p>}
  {error&&<p role="alert" className="mt-3 text-sm">{error}</p>}
  {wall.next_cursor&&<button type="button" disabled={moreBusy} className="mt-4 rounded border px-3 py-2 text-sm" onClick={()=>void more()}>{moreBusy?"Loading…":"Load more posts"}</button>}
 </MemberWallAppearance>;
}
