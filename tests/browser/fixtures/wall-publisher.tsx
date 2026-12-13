import {createRoot} from 'react-dom/client';
import WallPublisherPanel from '../../../components/wall-publisher-panel';
import {state} from './wall-publisher-supabase';
const params=new URLSearchParams(location.search);
state.role=params.get('role')??'admin';state.contextFail=params.has('fail');
window.fetch=async(input,init)=>{
 if(input!=='/api/community/wall-photos'||init?.method!=='POST'||!(init.body instanceof File))throw new Error('Unexpected fixture fetch');
 const headers=new Headers(init.headers);
 state.uploads.push({requestId:headers.get('x-wall-request-id'),scopes:headers.get('x-wall-scopes'),type:headers.get('content-type'),bytes:init.body.size});
 if(state.uploadFail)return new Response('{}',{status:503});
 return new Response(JSON.stringify({object_path:`00000000-0000-4000-8000-000000000001/${headers.get('x-wall-request-id')}/${'a'.repeat(64)}.jpg`}),{status:200,headers:{'Content-Type':'application/json'}});
};
createRoot(document.getElementById('fixture-root')!).render(<main className="mx-auto max-w-2xl p-4"><h1>Wall publisher preview</h1><WallPublisherPanel/></main>);
