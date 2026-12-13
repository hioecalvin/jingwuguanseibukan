import {createRoot} from 'react-dom/client';
import {useState} from 'react';
import MemberWallAppearance from '../../../components/member-wall-appearance';
import MemberWallWallpaper, {type WallpaperState} from '../../../components/member-wall-wallpaper';
import {defaultWallAppearance,type WallAppearance} from '../../../lib/wall-appearance';
const uploadsEnabled=new URLSearchParams(location.search).get('uploads')!=='disabled';
const state={saved:{...defaultWallAppearance},saves:0,fail:false,wallpaper:{version:0,has_photo:!uploadsEnabled} as WallpaperState,wallpaperChanges:0};
declare global {interface Window {__wallAppearanceFixture:typeof state}}
window.__wallAppearanceFixture=state;
function Fixture(){
 const [viewer,setViewer]=useState(false);
 return <main className="mx-auto max-w-2xl p-4">
  <button className="mb-4 rounded border p-2" onClick={()=>setViewer(!viewer)}>{viewer?'Return to my wall':'View as another member'}</button>
  <MemberWallAppearance key={String(viewer)} initial={state.saved} canEdit={!viewer} onSave={async(value:WallAppearance)=>{
   state.saves++;await new Promise(resolve=>setTimeout(resolve,100));
   if(state.fail)throw new Error('Synthetic save failure');
   state.saved={...value,version:value.version+1};return state.saved;
  }}>
   <MemberWallWallpaper key={String(viewer)} memberId="JS-DEMO-01" initial={state.wallpaper} canEdit={!viewer} uploadsEnabled={uploadsEnabled} onSave={async(file,version)=>{
    state.wallpaperChanges++;await new Promise(resolve=>setTimeout(resolve,100));
    if(state.fail)throw new Error('Synthetic wallpaper failure');
    state.wallpaper={version:version+1,has_photo:!!file};return state.wallpaper;
   }} />
   <h1 className="text-lg font-semibold">Ari Sample · JS-DEMO-01</h1>
   <p className="mt-2">Aikido · Chushin · 1st Dan</p>
   <article className="mt-4 rounded border border-white/20 p-3"><h2>Training day</h2><p>A shared practice with classmates.</p></article>
  </MemberWallAppearance>
 </main>;
}
createRoot(document.getElementById('fixture-root')!).render(<Fixture/>);
