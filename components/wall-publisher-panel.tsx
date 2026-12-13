"use client";

import {useCallback,useEffect,useMemo,useRef,useState} from "react";
import {createClient} from "@/lib/supabase/client";
import {parseWallPost} from "@/lib/member-wall";
import {parseWallPublishingContext,parseWallTagPage,type WallPublishingContext} from "@/lib/wall-publisher";
import WallComposer,{type WallPostDraft,type WallScopeChoice} from "@/components/wall-composer";

import WallInstructorPanel from "@/components/wall-instructor-panel";

const noCandidates:never[]=[];

/** Mount only under the disabled-by-default member-walls flag. RPCs decide permission. */
export default function WallPublisherPanel(){
 const client=useMemo(()=>createClient(),[]);
 const [context,setContext]=useState<WallPublishingContext|null>(null);
 const [loading,setLoading]=useState(true),[error,setError]=useState("");
 const [refresh,setRefresh]=useState(0);
 // Keep confirmed upload results for the locked draft; an unconfirmed upload is safely retried server-side.
 const uploads=useRef<{requestId:string;paths:string[]}|null>(null);
 useEffect(()=>{
  let disposed=false;setLoading(true);setError("");setContext(null);
  void (async()=>{
   try{
    const result=await client.rpc("get_wall_publishing_context");
    if(disposed)return;
    if(result.error)throw new Error("Unavailable");
    setContext(parseWallPublishingContext(result.data));
   }catch{if(!disposed)setError("Wall publishing could not be loaded. Please try again.");}
   finally{if(!disposed)setLoading(false);}
  })();
  return ()=>{disposed=true;};
 },[client,refresh]);
 const loadTags=useCallback(async(scopes:readonly WallScopeChoice[],search:string,afterId:string|null)=>{
  if(!scopes.length)throw new Error("Choose a scope");
  const result=await client.rpc("get_wall_tag_candidates",{
   selected_scopes:scopes.map(scope=>({classId:scope.classId,dojoId:scope.dojoId})),
   search_text:search.trim(),after_id:afterId,page_size:25,
  });
  if(result.error)throw new Error("Unavailable");
  return parseWallTagPage(result.data,scopes.map(scope=>scope.id));
 },[client]);
 async function publish(draft:WallPostDraft){
  if(!context?.canPublish||!draft.scopes.length||draft.scopes.some(scope=>!context.allowedScopes.some(allowed=>allowed.classId===scope.classId&&allowed.dojoId===scope.dojoId)))throw new Error("Denied");
  if(uploads.current?.requestId!==draft.requestId)uploads.current={requestId:draft.requestId,paths:[]};
  const pending=uploads.current;
  for(let index=pending.paths.length;index<draft.images.length;index++){
   const response=await fetch("/api/community/wall-photos",{
    method:"POST",credentials:"same-origin",cache:"no-store",
    headers:{"content-type":draft.images[index].type,"x-wall-request-id":draft.requestId,"x-wall-scopes":JSON.stringify(draft.scopes)},
    body:draft.images[index],
   });
   if(!response.ok)throw new Error("Upload could not be confirmed");
   const result:unknown=await response.json();
   const path=result&&typeof result==="object"&&"object_path" in result?result.object_path:null;
   if(typeof path!=="string"||!new RegExp(`^[0-9a-f-]{36}/${draft.requestId}/[0-9a-f]{64}\\.jpg$`).test(path))throw new Error("Invalid private upload result");
   pending.paths.push(path);
  }
  const result=await client.rpc("publish_wall_post",{
   request_id:draft.requestId,post_title:draft.title,post_body:draft.description,event_date:draft.eventDate,event_time:draft.eventTime,
   selected_scopes:draft.scopes,tagged_member_ids:draft.taggedMemberIds,photo_paths:[...new Set(pending.paths)],
  });
  if(result.error)throw new Error("Publication could not be confirmed");
  parseWallPost(result.data);
  uploads.current=null;
 }
 if(loading)return <p role="status" className="mt-6 text-sm text-neutral-400">Checking wall publishing access…</p>;
 if(error)return <div className="mt-6 rounded-xl border border-neutral-800 p-4"><p role="alert">{error}</p><button type="button" className="mt-2 text-sm underline" onClick={()=>setRefresh(value=>value+1)}>Retry publishing access</button></div>;
 if(!context?.canPublish||!context.allowedScopes.length)return null;
 return <div className="mt-6 space-y-4"><WallComposer {...context} tagCandidates={noCandidates} loadTagCandidates={loadTags} onSubmit={publish}/>{process.env.NEXT_PUBLIC_WALL_INSTRUCTOR_PUBLISHING_ENABLED === "true" && <details className="rounded-xl border border-neutral-800 p-4"><summary className="cursor-pointer font-semibold">Publish or correct an instructor appointment</summary><div className="mt-4"><WallInstructorPanel allowedScopes={context.allowedScopes} schoolDate={context.schoolDate}/></div></details>}</div>;
}
