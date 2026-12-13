import {timelinePage} from './timeline-data';
export const id=(n:number)=>`00000000-0000-4000-8000-${String(n).padStart(12,'0')}`;
const params=new URLSearchParams(location.search);
let releaseDictionaryResponse:(()=>void)|null=null;
export const state={fail:params.has('fail'),admin:params.has('admin'),visitor:params.has('visitor'),conflictNextSave:false,pageSize:25,holdNextDictionary:false,pendingDictionary:0,releaseDictionary:()=>{releaseDictionaryResponse?.();releaseDictionaryResponse=null;},calls:[] as {name:string;args:Record<string,unknown>}[]};
declare global {interface Window {__classLearning:typeof state}}
window.__classLearning=state;
const classes=[{id:id(101),name:'Aikido',dojos:[]},{id:id(102),name:'Taijiquan',dojos:[]}];
const rows=[{id:id(301),class_id:id(101),language:'japanese',script:'日本語 fixture',pronunciation:'romaji fixture',bahasa:'Latihan fixture',status:'published',revision:1,martial_arts:[{id:id(101),name:'Aikido'}]},{id:id(302),class_id:id(101),language:'chinese',script:'中文 fixture',pronunciation:'pinyin fixture',bahasa:'Gerakan fixture',status:'published',revision:1,martial_arts:[{id:id(101),name:'Aikido'}]}];
async function execute(name:string,args:Record<string,unknown>){
 state.calls.push({name,args});if(state.fail)return {data:null,error:{message:'Synthetic failure'}};
 if(name==='get_wall_timeline')return {data:timelinePage(args),error:null};
 if(name==='get_my_enrolled_classes')return {data:{classes:state.visitor?[]:classes},error:null};
 if(name==='get_dictionary_management_classes')return {data:state.admin?classes:[],error:null};
 if(name==='get_class_learning_context')return {data:{id:args.target_class,name:classes.find(c=>c.id===args.target_class)?.name??'Unknown',active:true,description:'Approved class description fixture.',revision:1,enrolled:!state.visitor,can_manage:state.admin},error:null};
 if(name==='get_dojo_contact_details')return {data:[{dojo_id:id(201),class_id:id(101),dojo_name:'Fixture Dojo',class_name:'Aikido',active:true,can_manage:false,version:0,maps_url:'https://www.google.com/maps',instagram_username:'fixturedojo',address:'Fixture address',contact_name:null,contact_phone:null}],error:null};
 if(name==='get_regular_schedules_with_whatsapp')return {data:[{schedule_id:id(401),class_id:id(101),dojo_id:id(201),day_of_week:0,start_time:'09:00:00',finish_time:'10:00:00',venue:'Fixture hall',notes:'Fixture notes',instructor_name:'Fixture Instructor',instructor_rank:'2nd Dan',instructor_whatsapp:'081234567890'},{schedule_id:id(402),class_id:id(101),dojo_id:id(201),day_of_week:1,start_time:'16:00:00',finish_time:'17:00:00',venue:null,notes:null,instructor_name:'Fixture Instructor',instructor_rank:'2nd Dan',instructor_whatsapp:'081234567890'}],error:null};
 if(name==='get_my_available_class_enrollments')return {data:state.visitor?[{class_id:id(101),class_name:'Aikido',dojo_id:id(201),dojo_name:'Fixture Dojo'}]:[],error:null};
 if(name==='get_my_class_enrollment_requests')return {data:[],error:null};
 if(name==='get_class_dictionary'){
  if(state.visitor&&!state.admin)return {data:null,error:{message:'No enrollment'}};
  if(args.include_unpublished&&!state.admin)return {data:null,error:{message:'Administrative access required'}};
  const matching=rows.filter(e=>e.class_id===args.target_class&&(e.status==='published'||(state.admin&&args.include_unpublished))&&(!args.before_id||e.id>String(args.before_id))&&(!args.entry_language||e.language===args.entry_language)&&(!args.search_text||(e.bahasa+e.script+e.pronunciation).toLowerCase().includes(String(args.search_text).toLowerCase()))).sort((a,b)=>a.id.localeCompare(b.id));
  const items=matching.slice(0,Math.min(Number(args.page_size)||25,state.pageSize)).map(e=>({...e}));
  const result={data:{items,next_cursor:matching.length>items.length?{id:items.at(-1)!.id}:null,can_manage:state.admin},error:null};
  if(state.holdNextDictionary){state.holdNextDictionary=false;state.pendingDictionary++;await new Promise<void>(resolve=>{releaseDictionaryResponse=resolve;});state.pendingDictionary--;}
  return result;
 }
 if(name==='save_class_dictionary_entry'){
  if(!state.admin)return {data:null,error:{message:'Denied'}};
  const existing=rows.find(e=>e.id===args.entry_id&&e.class_id===args.target_class);
  if(state.conflictNextSave){state.conflictNextSave=false;if(existing)existing.revision++;return {data:null,error:{code:'40001',message:'Entry changed; reload before saving'}};}
  if(args.entry_id&&(!existing||existing.revision!==args.expected_revision))return {data:null,error:{code:'40001',message:'Entry changed; reload before saving'}};
  const saved={id:existing?.id??id(900+rows.length),class_id:String(args.target_class),language:String(args.entry_language),script:String(args.entry_script),pronunciation:String(args.entry_pronunciation),bahasa:String(args.entry_bahasa),status:String(args.entry_status),revision:(existing?.revision??0)+1,martial_arts:[{id:String(args.target_class),name:classes.find(c=>c.id===args.target_class)?.name??'Unknown'}]};
  if(existing)Object.assign(existing,saved);else rows.push(saved);
  return {data:saved,error:null};
 }
 return {data:null,error:{message:'Unexpected fixture RPC'}};
}
const client={rpc(name:string,args:Record<string,unknown>={}) {const query={then(resolve:(r:unknown)=>unknown,reject?:(e:unknown)=>unknown){return execute(name,args).then(resolve,reject);},eq(){if(name!=="get_regular_schedules_with_whatsapp")throw Error("Scalar JSONB RPC cannot have a table-column filter");return query;}};return query;}};
export function createClient(){return client;}
