import {createRoot} from 'react-dom/client';
import CommunityFeedPanel from '../../../components/community-feed-panel';
import DojoWallPanel from '../../../components/dojo-wall-panel';
import {id} from './community-feed-supabase';
import DojosPage from '../../../app/(member)/dojos/page';
createRoot(document.getElementById('fixture-root')!).render(new URLSearchParams(location.search).has('directory')?<DojosPage/>:<main className="mx-auto max-w-3xl space-y-6 p-4 text-white"><CommunityFeedPanel/><DojoWallPanel initialDojoId={new URLSearchParams(location.search).has('zhongxin')?id(102):id(101)} rows={[{dojo_id:id(101),class_name:'Aikido'},{dojo_id:id(102),class_name:'Karate'}]}/></main>);
