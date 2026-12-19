"use client";
import {ActivityHeading,ActivityTime} from "@/components/wall-activity";
import {useRef,useState} from "react";
import type {WallPost} from "@/lib/member-wall";
import MemberIdLink from "@/components/member-id-link";
import WallComments from "@/components/wall-comments";
export default function WallPostCard({post,onLike,onRefresh}:{post:WallPost;onLike:(desired:boolean)=>Promise<void>;onRefresh:()=>Promise<void>}){
 const [busy,setBusy]=useState(false),[error,setError]=useState("");const sending=useRef(false);
 async function like(){if(sending.current)return;sending.current=true;setBusy(true);setError("");try{await onLike(!post.liked);}catch{setError("The reaction could not be updated. Please refresh the wall.");}finally{sending.current=false;setBusy(false);}}
 return <article className="rounded-xl border border-white/20 p-3" aria-label={post.title}>
  <ActivityHeading type="post">
   <h3 className="font-semibold">{post.title}</h3>
   <ActivityTime value={post.recorded_at} prefix="Posted "/>
  </ActivityHeading>
  <p className="mt-3 inline-block rounded-lg bg-current/5 px-2 py-1 text-xs opacity-90"><time dateTime={post.event_date}>{post.event_date}</time>{post.event_time?` · ${post.event_time.slice(0,5)} (${post.event_timezone})`:""}{post.historical?" · Historical event":""}</p>
  <p className="mt-3 whitespace-pre-wrap break-words text-sm">{post.description}</p>
  {post.photos.length>0&&<div className="mt-3 grid grid-cols-1 gap-2 sm:grid-cols-2" aria-label="Post photos">{post.photos.map(position=>
   // Private same-origin route rechecks post visibility on every image request.
   // eslint-disable-next-line @next/next/no-img-element
   <img key={position} src={`/api/community/wall-photos?post=${encodeURIComponent(post.id)}&photo=${position}`} alt={`Photo ${position} for ${post.title}`} loading="lazy" className="max-h-96 w-full rounded-lg object-contain"/>
  )}</div>}
  {post.tagged_members.length>0&&<ul className="mt-3 flex flex-wrap gap-2 text-xs" aria-label="Tagged members">{post.tagged_members.map(tag=><li key={tag.member_id}><MemberIdLink memberId={tag.member_id}>{tag.name} · {tag.member_id}</MemberIdLink></li>)}</ul>}
  <div className="mt-3 grid grid-cols-2 gap-1 border-t border-current/15 pt-2">
  <button type="button" aria-pressed={post.liked} disabled={busy} onClick={()=>void like()} className="min-h-11 rounded-lg text-sm font-medium hover:bg-current/10 aria-pressed:bg-sky-400/15 aria-pressed:text-sky-300">{post.liked?"Liked":"Like"} · {post.like_count}</button>
  <WallComments postId={post.id} count={post.comment_count} canComment={post.can_comment} canModerate={post.can_moderate} onChanged={onRefresh}/>
  </div>
  {error&&<p role="alert" className="mt-2 text-sm">{error}</p>}
 </article>;
}
