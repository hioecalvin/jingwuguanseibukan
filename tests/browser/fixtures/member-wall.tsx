import {createRoot} from 'react-dom/client';
import MemberWallPanel from '../../../components/member-wall-panel';
import {state} from './member-wall-supabase';
const params=new URLSearchParams(location.search);
state.fail=params.has('fail');state.hidden=params.has('hidden');state.other=params.has('visitor');
createRoot(document.getElementById('fixture-root')!).render(<main className="mx-auto max-w-3xl p-4 text-white"><MemberWallPanel key="JS-DEMO-01" memberId="JS-DEMO-01"/></main>);
