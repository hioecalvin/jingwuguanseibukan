"use client";
import {ActivityTime} from "@/components/wall-activity";
import {useId,useMemo,useRef,useState,type FormEvent} from "react";
import {createClient} from "@/lib/supabase/client";
import {parseWallComments,type WallComment,type WallCommentPage} from "@/lib/member-wall";
import MemberIdLink from "@/components/member-id-link";

export default function WallComments({postId,count,canComment,canModerate,onChanged}:{
 postId:string;count:number;canComment:boolean;canModerate:boolean;onChanged:()=>Promise<void>;
}){
 const client=useMemo(()=>createClient(),[]),label=useId();
 const [open,setOpen]=useState(false),[page,setPage]=useState<WallCommentPage|null>(null),[busy,setBusy]=useState(false);
 const [error,setError]=useState(""),[body,setBody]=useState(""),[editing,setEditing]=useState<WallComment|null>(null);
 const [editBody,setEditBody]=useState("");const active=useRef(false);
 const [pending,setPending]=useState<{id:string;body:string}|null>(null);
 async function load(more=false){
  const cursor=more?page?.next_cursor:null;
  const result=await client.rpc("get_wall_comments",{target_post:postId,page_size:25,...(cursor?{before_created:cursor.created_at,before_id:cursor.id}:{})});
  if(result.error||!result.data){setPage(null);if(!result.error)await onChanged();throw new Error("Comments unavailable");}
  const next=parseWallComments(result.data);
  if(pending&&next.comments.some(comment=>comment.id===pending.id&&comment.is_mine)){setPending(null);setBody("");}
  setPage(current=>{if(!more||!current)return next;const seen=new Set(current.comments.map(c=>c.id));return {...next,comments:[...current.comments,...next.comments.filter(c=>!seen.has(c.id))]};});
 }
 async function perform(action:()=>Promise<void>){
  if(active.current)return;active.current=true;setBusy(true);setError("");
  try{await action();}catch{setError("Could not confirm the change. Reload comments to check the latest version before editing or deleting again.");}
  finally{active.current=false;setBusy(false);}
 }
 async function submit(event:FormEvent){
  event.preventDefault();if(!canComment||!body.trim())return;
  await perform(async()=>{
   const request=pending??{id:crypto.randomUUID(),body:body.trim()};setPending(request);
   const result=await client.rpc("save_wall_comment",{target_post:postId,comment_id:request.id,expected_version:0,comment_body:request.body});
   if(result.error||!result.data)throw new Error("Comment not confirmed");
   setPending(null);setBody("");await load();await onChanged();
  });
 }
 async function saveEdit(event:FormEvent){
  event.preventDefault();if(!editing||!canComment||!editBody.trim())return;
  await perform(async()=>{
   const result=await client.rpc("save_wall_comment",{target_post:postId,comment_id:editing.id,expected_version:editing.version,comment_body:editBody.trim()});
   if(result.error||!result.data)throw new Error("Stale comment");setEditing(null);await load();await onChanged();
  });
 }
 return <div className="contents">
  <button type="button" aria-expanded={open} aria-controls={label} className="min-h-11 rounded-lg text-sm font-medium hover:bg-current/10 aria-expanded:bg-current/10" disabled={busy} onClick={()=>{setOpen(!open);if(!open&&!page)void perform(()=>load());}}>{count} {count===1?"comment":"comments"}</button>
  {open&&<section id={label} aria-label="Post comments" className="col-span-2 mt-2 min-w-0 space-y-3">
   <button type="button" disabled={busy} className="text-xs underline" onClick={()=>void perform(async()=>{setEditing(null);await load();await onChanged();})}>Reload comments</button>
   {busy&&<p role="status" className="text-xs">Updating comments…</p>}
   {page?.comments.map(comment=><div key={comment.id} className="rounded border border-white/15 p-3" aria-label={`Comment by ${comment.author_name}`}>
    <div className="text-xs">{comment.author_member_id?<MemberIdLink memberId={comment.author_member_id}>{comment.author_name}</MemberIdLink>:comment.author_name} · <ActivityTime value={comment.created_at}/></div>
    {editing?.id===comment.id?<form onSubmit={saveEdit} className="mt-2 space-y-2">
     <label className="block text-xs" htmlFor={`${label}-edit`}>Edit comment</label>
     <textarea id={`${label}-edit`} disabled={busy} required maxLength={2000} value={editBody} onChange={e=>setEditBody(e.target.value)} className="w-full rounded border bg-neutral-950 p-2 text-sm text-white"/>
     <button disabled={busy||!editBody.trim()} className="rounded border px-3 py-2 text-xs" type="submit">Save comment</button>
     <button disabled={busy} type="button" className="ml-2 text-xs underline" onClick={()=>setEditing(null)}>Cancel edit</button>
    </form>:<p className="mt-2 whitespace-pre-wrap break-words text-sm">{comment.body}</p>}
    <div className="mt-2 flex gap-3 text-xs">
     {comment.is_mine&&canComment&&<button disabled={busy} type="button" className="underline" onClick={()=>{setEditing(comment);setEditBody(comment.body);}}>Edit</button>}
     {(comment.is_mine||canModerate)&&<button disabled={busy} type="button" className="underline" onClick={()=>void perform(async()=>{
      const result=await client.rpc("delete_wall_comment",{target_post:postId,comment_id:comment.id,expected_version:comment.version});
      if(result.error||result.data!==true)throw new Error("Delete not confirmed");setEditing(null);await load();await onChanged();
     })}>{comment.is_mine?"Delete":"Remove comment"}</button>}
    </div>
   </div>)}
   {page&&!page.comments.length&&<p className="text-sm">No comments yet.</p>}
   {page?.next_cursor&&<button type="button" disabled={busy} onClick={()=>void perform(()=>load(true))} className="rounded border px-3 py-2 text-xs">Load more comments</button>}
   {canComment&&page&&<form onSubmit={submit} className="space-y-2">
    <label htmlFor={`${label}-new`} className="block text-sm">Add a comment</label>
    <textarea id={`${label}-new`} disabled={busy} readOnly={!!pending} required maxLength={2000} value={body} onChange={e=>setBody(e.target.value)} className="w-full rounded border bg-neutral-950 p-2 text-sm text-white"/>
    {pending&&<p className="text-xs">This draft is waiting for confirmation. Retry it unchanged, or reload comments to check whether it was saved.</p>}
    <button type="submit" disabled={busy||!body.trim()} className="rounded border px-3 py-2 text-sm">{pending?"Retry comment":"Post comment"}</button>
    {pending&&<><button type="button" disabled={busy} className="ml-2 text-xs underline" onClick={()=>{setPending(null);setBody("");}}>Discard unconfirmed draft</button><p className="text-xs">Discarding clears this draft only. A comment already saved remains in the list.</p></>}
   </form>}
   {error&&<p role="alert" className="text-sm text-red-300">{error}</p>}
  </section>}
 </div>;
}
