import type {WallEmailPreference} from '../../../lib/wall-email-preferences';
const params=new URLSearchParams(location.search);
export const state={fail:params.has('fail'),malformed:params.has('malformed'),loseResponse:false,calls:[] as {name:string;args:Record<string,unknown>}[],saved:{enabled:params.has('paused'),effective:false,can_enable:!params.has('unverified')&&!params.has('paused'),version:params.has('paused')?1:0} as WallEmailPreference};
declare global{interface Window{__wallEmailPreferenceFixture:typeof state}}
window.__wallEmailPreferenceFixture=state;
const client={rpc:async(name:string,args:Record<string,unknown>={})=>{
 state.calls.push({name,args});await new Promise(resolve=>setTimeout(resolve,15));
 if(state.fail)return {data:null,error:{message:'Synthetic failure'}};
 if(name==='get_my_wall_email_preference')return {data:state.malformed?{enabled:'yes'}:{...state.saved,consent_address:'private@example.invalid'},error:null};
 if(name==='save_my_wall_email_preference'){
  if(args.expected_version!==state.saved.version||args.enable_email&&!state.saved.can_enable)return {data:null,error:{message:'Stale or ineligible'}};
  state.saved={...state.saved,enabled:!!args.enable_email,effective:!!args.enable_email&&state.saved.can_enable,version:state.saved.version+1};
  if(state.loseResponse){state.loseResponse=false;return {data:null,error:{message:'Lost response after saving'}};}
  return {data:{...state.saved},error:null};
 }
 throw new Error(`Unexpected fixture RPC: ${name}`);
}};
export function createClient(){return client;}
