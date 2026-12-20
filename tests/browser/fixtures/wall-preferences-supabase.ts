import type {WallPreferences} from '../../../lib/wall-preferences';
const params=new URLSearchParams(location.search);
export const state={fail:params.has('fail'),malformed:params.has('malformed'),loseResponse:false,calls:[] as {name:string;args:Record<string,unknown>}[],saved:{birthday_enabled:params.has('paused'),effective_birthday:false,can_enable_birthday:!params.has('minor')&&!params.has('paused'),version:params.has('paused')?1:0} as WallPreferences};
declare global{interface Window{__wallPreferenceFixture:typeof state}}
window.__wallPreferenceFixture=state;
const anniversary={enabled:params.has("wasEnabled"),eligible:!params.has("minor")&&!params.has("missing"),effective:false,version:0};
const client={rpc:async(name:string,args:Record<string,unknown>={})=>{
 state.calls.push({name,args});await new Promise(resolve=>setTimeout(resolve,15));
 if(state.fail)return {data:null,error:{message:'Synthetic failure'}};
 if(name==="get_my_anniversary_preference")return {data:state.malformed?{enabled:"yes"}:{...anniversary},error:null};
 if(name==="save_my_anniversary_preference"){
  if(args.expected_version!==anniversary.version||typeof args.enable_anniversary!=="boolean"||(args.enable_anniversary&&!anniversary.eligible))return {data:null,error:{message:"Unavailable"}};
  anniversary.enabled=args.enable_anniversary;
  anniversary.effective=anniversary.enabled&&anniversary.eligible;
  anniversary.version++;
  if(state.loseResponse){state.loseResponse=false;return {data:null,error:{message:"Lost response"}};}
  return {data:{...anniversary},error:null};
 }
 if(name==='get_my_wall_preferences')return {data:state.malformed?{birthday_enabled:'yes'}:{...state.saved,date_of_birth:'2000-01-01'},error:null};
 if(name==='save_my_wall_preferences'){
  if(args.expected_version!==state.saved.version||args.enable_birthday&&!state.saved.can_enable_birthday)return {data:null,error:{message:'Stale or ineligible'}};
  state.saved={...state.saved,birthday_enabled:!!args.enable_birthday,effective_birthday:!!args.enable_birthday&&state.saved.can_enable_birthday,version:state.saved.version+1};
  if(state.loseResponse){state.loseResponse=false;return {data:null,error:{message:'Lost response after saving'}};}
  return {data:{...state.saved},error:null};
 }
 throw new Error(`Unexpected fixture RPC: ${name}`);
}};
export function createClient(){return client;}
