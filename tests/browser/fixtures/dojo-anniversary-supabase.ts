const scopes=[{dojo_id:'dojo-a',dojo_name:'Chushin',class_name:'Aikido'},{dojo_id:'dojo-b',dojo_name:'Chushin',class_name:'Karate'}];
export const anniversaryState={saved:{source_id:null as string|null,established_date:null as string|null,evidence_reference:null as string|null,version:0,scopes},writes:0,fail:false};
declare global {interface Window {anniversaryState:typeof anniversaryState}}
window.anniversaryState=anniversaryState;
export function createClient(){return {rpc:async(name:string,args:Record<string,unknown>)=>{
 if(JSON.stringify(args.target_dojos)!==JSON.stringify(['dojo-a','dojo-b']))throw Error('Incomplete shared dojo scope');
 if(name==='get_dojo_anniversary_details')return {data:{...anniversaryState.saved},error:null};
 if(name==='save_dojo_anniversary_details'){
  anniversaryState.writes++;
  if(anniversaryState.fail)return {data:null,error:{code:'40001'}};
  if(args.expected_version!==anniversaryState.saved.version)throw Error('Wrong version');
  anniversaryState.saved={...anniversaryState.saved,source_id:'source-a',established_date:String(args.original_date),evidence_reference:String(args.evidence_reference),version:anniversaryState.saved.version+1};
  return {data:{...anniversaryState.saved},error:null};
 }
 throw Error('Unexpected anniversary RPC');
}};}
