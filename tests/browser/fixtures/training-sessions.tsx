import { createRoot } from 'react-dom/client';
import TrainingSessionsPage from '../../../app/admin/training-sessions/page';
const root = document.getElementById('fixture-root');
if (!root) throw new Error('Fixture root missing');
let unavailable = false;
try { TrainingSessionsPage(); } catch (error) {
  if (!(error instanceof Error) || error.message !== 'NEXT_HTTP_ERROR_FALLBACK;404') throw error;
  unavailable = true;
}
if (!unavailable) throw new Error('Training page was not disabled');
createRoot(root).render(<main><h1>Page not found</h1></main>);
