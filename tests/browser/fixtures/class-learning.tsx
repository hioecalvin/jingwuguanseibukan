import {createRoot} from 'react-dom/client';
import ClassAboutPage from '../../../components/class-about-page';
import ClassTimeline from '../../../components/class-timeline';
import ClassDictionary from '../../../components/class-dictionary';
import MyClassNavigation from '../../../components/my-class-navigation';
import {id} from './class-learning-supabase';
const path=location.pathname,parts=path.split('/'),classId=parts[2]||id(101);
createRoot(document.getElementById('fixture-root')!).render(<div className="mx-auto max-w-4xl p-4 text-neutral-100">{path.endsWith('/timeline')?<ClassTimeline classId={classId}/>:path.endsWith('/navigation')?<MyClassNavigation pathname={`/my-class/${id(101)}/about`}/>:path.endsWith('/dictionary')?<ClassDictionary classId={classId}/>:<ClassAboutPage classId={classId} enroll={path.endsWith('/enroll')}/>}</div>);
