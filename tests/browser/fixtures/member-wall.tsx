import {createRoot} from 'react-dom/client';
import MemberWallPanel from '../../../components/member-wall-panel';
import MemberProfileTabs from '../../../components/member-profile-tabs';
import {state} from './member-wall-supabase';
const params=new URLSearchParams(location.search);
state.fail=params.has('fail');state.hidden=params.has('hidden');state.other=params.has('visitor');
createRoot(document.getElementById('fixture-root')!).render(
 <main className="mx-auto max-w-3xl p-4 text-white">
  {params.has('tabs') ? <MemberProfileTabs enabled={!params.has('disabled')} memberId={params.has('missing')?null:'JS-DEMO-01'}>
   <h2>Classes and dojos</h2>
   {!state.other && <label>Profile draft<input type="text"/></label>}
  </MemberProfileTabs> : <MemberWallPanel key="JS-DEMO-01" memberId="JS-DEMO-01"/>}
 </main>
);
