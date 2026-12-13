import {createRoot} from 'react-dom/client';
import WallComposer, {type WallPostDraft} from '../../../components/wall-composer';
const id=(n:number)=>`00000000-0000-4000-8000-${String(n).padStart(12,'0')}`;
const role=new URLSearchParams(location.search).get('role')??'admin';
const scopes=[{id:'a',classId:id(101),dojoId:id(201),className:'Aikido',dojoName:'Chushin'},
 {id:'b',classId:id(102),dojoId:id(202),className:'Karate',dojoName:'Chushin'},
 {id:'c',classId:id(101),dojoId:id(203),className:'Aikido',dojoName:'Kagami'}];
export const state={submissions:[] as WallPostDraft[],fail:false};
declare global {interface Window {__wallComposerFixture:typeof state}}
window.__wallComposerFixture=state;
createRoot(document.getElementById('fixture-root')!).render(<main className="mx-auto max-w-2xl p-4">
 <h1 className="mb-4 text-xl">Community wall preview</h1>
 <WallComposer canPublish={role==='admin'||role==='superadmin'} allowedScopes={role==='superadmin'?scopes:scopes.slice(0,2)}
  tagCandidates={[{recordId:id(2),memberId:'JS-0002',name:'Alice Sample',scopeIds:['a']},
   {recordId:id(3),memberId:'JS-0003',name:'Bob Sample',scopeIds:['b']},
   {recordId:id(8),memberId:'JS-0008',name:'Zed Unclaimed',scopeIds:['a']}]}
  schoolDate="2026-11-13" schoolTime="12:00" schoolTimezone="Asia/Jakarta" onSubmit={async draft=>{
   state.submissions.push(draft);await new Promise(resolve=>setTimeout(resolve,100));
   if(state.fail)throw new Error('Synthetic uncertain request');
  }}/>
 </main>);
