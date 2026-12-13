import {createRoot} from 'react-dom/client';
import DojoAnniversaryEditor from '../../../components/dojo-anniversary-editor';
createRoot(document.getElementById('fixture-root')!).render(<main className="p-4"><DojoAnniversaryEditor dojoIds={['dojo-a','dojo-b']}/></main>);
