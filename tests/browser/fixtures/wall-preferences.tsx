import {createRoot} from 'react-dom/client';
import MemberWallPreferences from '../../../components/member-wall-preferences';
import MemberAnniversaryPreference from '../../../components/member-anniversary-preference';
createRoot(document.getElementById('fixture-root')!).render(<main className="mx-auto max-w-xl p-4 text-white"><MemberWallPreferences/>{new URLSearchParams(location.search).has("anniversary") && <MemberAnniversaryPreference/>}</main>);
