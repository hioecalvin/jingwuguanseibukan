"use client";
import {useId,useState} from "react";
import CommunityFeedPanel from "@/components/community-feed-panel";
import type {DojoContact} from "@/lib/dojo-contact";

export default function DojoWallPanel({rows,initialDojoId}:{rows:Pick<DojoContact,"dojo_id"|"class_name">[];initialDojoId?:string}){
 const fieldId=useId();
 const [selected,setSelected]=useState(initialDojoId??"");
 const [sharedName,setSharedName]=useState<string|null>(null);
 const dojoId=rows.some(row=>row.dojo_id===selected)?selected:rows[0]?.dojo_id;
 if(!dojoId)return null;
 return <div className="mt-4 space-y-3">
  {!sharedName&&<label htmlFor={fieldId} className="block text-sm">Wall class<select id={fieldId} value={dojoId} onChange={event=>setSelected(event.target.value)} className="mt-1 block min-h-11 w-full rounded border border-neutral-600 bg-neutral-950 px-3 py-2">
   {rows.map(row=><option key={row.dojo_id} value={row.dojo_id}>{row.class_name}</option>)}
  </select></label>}
  <CommunityFeedPanel key={dojoId} dojoId={dojoId} onWallName={setSharedName}/>
 </div>;
}
