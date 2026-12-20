import {timelinePage} from './timeline-data';
import {createClient as memberClient,state as memberState} from './member-wall-supabase';
export const id=(n:number)=>`00000000-0000-4000-8000-${String(n).padStart(12,'0')}`;
const params=new URLSearchParams(location.search);
export const state={fail:params.has('fail'),malformed:params.has('malformed'),moreFail:false,slow:params.has('slow-dojo'),calls:[] as {name:string;args:Record<string,unknown>}[],release:()=>{}};
const delay=new Promise<void>(resolve=>{state.release=resolve;});
memberState.posts[0].historical=false;memberState.posts[1].historical=false;
declare global{interface Window{__communityFeedFixture:typeof state}}
window.__communityFeedFixture=state;
const sort='2026-11-14T12:00:00';
const announcement={kind:'announcement',id:id(500),sort_key:sort,title:'School notice',description:'Safe <script>text only</script>',created_at:'2026-11-14T05:00:00Z'};
const wall=(index:number)=>({kind:'wall',id:memberState.posts[index].id,sort_key:sort,post:{...memberState.posts[index]}});
const client={rpc:async(name:string,args:Record<string,unknown>={})=>{
 state.calls.push({name,args});
 if(name==='get_my_member_directory_v3')return state.fail ? {data:null,error:{message:'Unavailable'}} : {data:[
  {member_id:'JS-DEMO-02',full_name:'Blair Example',enrollments:[{class_name:'Karate',home_dojo:'Chushin Dojo',current_rank:null}]},
  {member_id:'JS-DEMO-01',full_name:'Alex Example',enrollments:[
   {class_name:'Aikido',home_dojo:'Chushin',current_rank:'2nd Kyu'},
   {class_name:'Karate',home_dojo:'Chushin Dojo',current_rank:'3rd Kyu'},
   {class_name:'Taijiquan',home_dojo:'Zhongxin',current_rank:'Chuyi'}]},
  {member_id:'JS-DEMO-03',full_name:'Other Example',enrollments:[
   {class_name:'Karate',home_dojo:'Chushin',current_rank:'4th Kyu'},
   {class_name:'Aikido',home_dojo:'Other',current_rank:'5th Kyu'}]}
 ],error:null};
 if(name==='get_dojo_contact_details')return {data:[['Chushin','Aikido'],['Chushin Dojo','Karate'],['Zhongxin','Taijiquan'],['Zhongxin','Xingyiquan'],['Zhongxin','Kungfu Kids']].map(([dojo_name,class_name],index)=>({dojo_id:id(101+index),class_id:id(201+index),dojo_name,class_name,active:true,can_manage:false,version:0,contact_name:null,contact_phone:null,instagram_username:null,address:null,maps_url:null})),error:null};
 if(name==='get_shared_dojo_contact_details')return {data:[{version_token:'fixture',maps_url:null,instagram_username:null,can_manage:false,has_conflicts:false,source_values:[]}],error:null};
 if(name==='get_community_home_feed'){
  if(state.fail||(args.before_id&&state.moreFail))return {data:null,error:{message:'Synthetic failure'}};
  if(state.malformed)return {data:{items:[{...wall(0),id:id(999)}],next_cursor:null},error:null};
  return {data:{items:args.before_id?[wall(0),wall(1)]:[announcement,wall(0)],next_cursor:args.before_id?null:{id:memberState.posts[0].id,sort_key:sort}},error:null};
 }
 if(name==='get_wall_timeline'){
  if(params.has('timeline'))return {data:timelinePage(args),error:null};
  const wrap=(post:typeof memberState.posts[number])=>({kind:'wall',id:post.id,sort_key:post.event_date+'T00:00:00',post});
  const aikido=args.target_dojo===id(101);
  if(aikido&&state.slow)await delay;
  if(params.has('shared-dojo'))return {data:{wall_name:'Chushin / Zhongxin',items:memberState.posts.map(post=>wrap({...post,historical:true})),next_cursor:null},error:null};
  const post={...memberState.posts[aikido?0:1],title:aikido?'Aikido dojo event':'Karate dojo event',historical:true};
  return {data:{items:[wrap(post)],next_cursor:null},error:null};
 }
 return memberClient().rpc(name,args);
}};
export function createClient(){return client;}
