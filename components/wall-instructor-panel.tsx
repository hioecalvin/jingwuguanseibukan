"use client";

import {useCallback,useMemo} from "react";
import {createClient} from "@/lib/supabase/client";
import {parseWallPost} from "@/lib/member-wall";
import WallInstructorComposer from "./wall-instructor-composer";
import {parseAppointmentPage,parseAppointmentPublication,type AppointmentDraft,type AppointmentScopeChoice,type AppointmentSource} from "@/lib/wall-instructor-publication";

type Props = {allowedScopes:readonly AppointmentScopeChoice[];schoolDate:string};
/** This adapter has a separate rollout gate from ordinary wall posts. */
export default function WallInstructorPanel(props:Props){
 if(process.env.NEXT_PUBLIC_MEMBER_WALLS_ENABLED !== "true" || process.env.NEXT_PUBLIC_WALL_INSTRUCTOR_PUBLISHING_ENABLED !== "true")return null;
 return <EnabledWallInstructorPanel {...props}/>;
}
function EnabledWallInstructorPanel({allowedScopes,schoolDate}:Props){
 const client=useMemo(()=>createClient(),[]);
 const loadSources=useCallback(async(scopes:readonly AppointmentScopeChoice[],search:string,after:string|null)=>{
  if(!scopes.length||scopes.some(s=>s.classId!==scopes[0].classId))throw new Error("Choose one class");
  const result=await client.rpc("get_wall_instructor_appointment_sources",{selected_scopes:scopes.map(({classId,dojoId})=>({classId,dojoId})),search_text:search,after_id:after,page_size:25});
  if(result.error)throw new Error("Appointment sources unavailable");
  return parseAppointmentPage(result.data,scopes[0].classId);
 },[client]);
 const loadPublication=useCallback(async(source:AppointmentSource)=>{
  const result=await client.rpc("get_wall_instructor_publication",{source_occurrence:source.id});
  if(result.error)throw new Error("Appointment state unavailable");
  return parseAppointmentPublication(result.data,source.classId,allowedScopes);
 },[client,allowedScopes]);
 const publish=useCallback(async(draft:AppointmentDraft)=>{
  if(!draft.scopes.length||draft.scopes.some(s=>!allowedScopes.some(a=>a.classId===s.classId&&a.dojoId===s.dojoId)))throw new Error("Posting scope unavailable");
  const common={request_id:draft.requestId,original_date:draft.originalDate,source_note:draft.sourceNote,selected_scopes:draft.scopes};
  const result=draft.existing
   ?await client.rpc("revise_wall_instructor_appointment",{...common,target_post:draft.existing.postId,expected_revision:draft.existing.revision,retract:draft.retract})
   :await client.rpc("publish_wall_instructor_appointment",{...common,source_occurrence:draft.sourceOccurrence});
  if(result.error)throw new Error("Appointment save unconfirmed");
  if(!draft.existing)parseWallPost(result.data);
  const read=await client.rpc("get_wall_instructor_publication",{source_occurrence:draft.sourceOccurrence});
  if(read.error)throw new Error("Appointment readback unconfirmed");
  const saved=parseAppointmentPublication(read.data,draft.scopes[0].classId,allowedScopes);
  if(!saved||saved.revision!==(draft.existing?draft.existing.revision+1:1)||saved.retracted!==draft.retract||saved.date!==draft.originalDate
   ||(draft.existing&&saved.postId!==draft.existing.postId)||saved.scopes.length!==draft.scopes.length||saved.scopes.some(s=>!draft.scopes.some(d=>d.classId===s.classId&&d.dojoId===s.dojoId)))throw new Error("Appointment changed; reload saved state");
  return saved;
 },[client,allowedScopes]);
 return <WallInstructorComposer allowedScopes={allowedScopes} schoolDate={schoolDate} loadSources={loadSources} loadPublication={loadPublication} onSubmit={publish}/>;
}
