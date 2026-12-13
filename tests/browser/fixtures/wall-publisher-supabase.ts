const id=(n:number)=>`00000000-0000-4000-8000-${String(n).padStart(12,'0')}`;
export const scopes=[{id:`${id(101)}:${id(201)}`,classId:id(101),dojoId:id(201),className:'Aikido',dojoName:'Chushin'},
 {id:`${id(102)}:${id(202)}`,classId:id(102),dojoId:id(202),className:'Karate',dojoName:'Chushin'}];
export const state={role:'admin',contextFail:false,tagFail:false,publishFail:false,uploadFail:false,malformedPost:false,
 calls:[] as {name:string;args:Record<string,unknown>}[],uploads:[] as {requestId:string|null;scopes:string|null;type:string|null;bytes:number}[]};
declare global{interface Window{__wallPublisherFixture:typeof state}}
window.__wallPublisherFixture=state;
const candidate=(n:number,name:string,scopeIds:string[])=>({recordId:id(n),memberId:`JS-${String(n).padStart(4,'0')}`,name,scopeIds});
const client={rpc:async(name:string,args:Record<string,unknown>={})=>{
 state.calls.push({name,args});
 if(name==='get_wall_publishing_context'){
  if(state.contextFail)return {data:null,error:{message:'Synthetic context failure'}};
  const allowed=state.role==='admin'||state.role==='superadmin';
  return {error:null,data:{canPublish:allowed,allowedScopes:allowed?scopes:[],schoolDate:'2026-11-14',schoolTime:'12:00',schoolTimezone:'Asia/Jakarta'}};
 }
 if(name==='get_wall_tag_candidates'){
  const selected=(args.selected_scopes as {classId:string;dojoId:string}[]).map(scope=>`${scope.classId}:${scope.dojoId}`);
  const search=String(args.search_text);
  let candidates=selected.includes(scopes[0].id)?[candidate(2,'Alice Sample',[scopes[0].id]),candidate(8,'Zed Unclaimed',[scopes[0].id])]:[candidate(3,'Bob Sample',[scopes[1].id])];
  let cursor: {recordId:string}|null=search||!selected.includes(scopes[0].id)?null:{recordId:id(8)};
  if(args.after_id){candidates=[candidate(9,'Cara Paged',[scopes[0].id])];cursor=null;}
  else if(search==='old'){candidates=[candidate(10,'Old Match',[selected[0]])];cursor=null;}
  else if(search==='new'){candidates=[candidate(11,'New Match',[selected[0]])];cursor=null;}
  else if(search)candidates=candidates.filter(c=>`${c.name} ${c.memberId}`.toLowerCase().includes(search.toLowerCase()));
  await new Promise(resolve=>setTimeout(resolve,search==='old'?450:20));
  if(state.tagFail)return {data:null,error:{message:'Synthetic tag failure'}};
  return {error:null,data:{candidates,next_cursor:cursor}};
 }
 if(name==='publish_wall_post'){
  if(state.publishFail)return {data:null,error:{message:'Synthetic response lost'}};
  if(state.malformedPost)return {data:{id:'invalid'},error:null};
  return {error:null,data:{id:id(401),title:args.post_title,description:args.post_body,event_date:args.event_date,event_time:args.event_time,event_timezone:'Asia/Jakarta',historical:true,
   liked:false,like_count:0,comment_count:0,can_comment:true,can_moderate:true,tagged_members:[],photos:[]}};
 }
 throw new Error(`Unexpected publisher RPC ${name}`);
}};
export function createClient(){return client;}
