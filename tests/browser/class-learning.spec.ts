import {test,expect} from './fixtures';
import {NAV_ORIGIN} from '../../scripts/browser-smoke-config.mjs';
const base='/my-class/00000000-0000-4000-8000-000000000101';
test('About shows class, dojos, Monday-first schedules and instructor contact before enrolled actions',async({page},info)=>{
 await page.goto(`${NAV_ORIGIN}${base}/about`);
 await expect(page.getByRole('heading',{name:'About Aikido'})).toBeVisible();
 await expect(page.getByText('Approved class description fixture.')).toBeVisible();
 const rows=page.getByRole('listitem');await expect(rows).toHaveCount(2);await expect(rows.first()).toContainText('Monday');await expect(rows.last()).toContainText('Sunday');
 await expect(page.getByText('Fixture Instructor / 2nd Dan').first()).toBeVisible();
 await expect(page.getByRole('link',{name:'wa.me/6281234567890'}).first()).toHaveAttribute('href','https://wa.me/6281234567890');
 await expect(page.getByRole('link',{name:'Dictionary',exact:true})).toHaveAttribute('href',base+'/dictionary');
 await expect(page.getByRole('link',{name:'Class Wall',exact:true})).toHaveAttribute('href',base+'/timeline');
 await expect(page.getByRole('link',{name:'Enroll in Class',exact:true})).toHaveCount(0);
 expect(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth)).toBe(true);
 await page.screenshot({path:info.outputPath('class-about.png'),fullPage:true});
});
test('nonmember About offers enrollment and does not expose dictionary or wall actions',async({page})=>{
 await page.goto(`${NAV_ORIGIN}${base}/about?visitor`);
 await expect(page.getByRole('link',{name:'Enroll in Class',exact:true})).toHaveAttribute('href',base+'/enroll');
 await expect(page.getByRole('link',{name:'Dictionary',exact:true})).toHaveCount(0);
 await expect(page.getByRole('link',{name:'Class Wall',exact:true})).toHaveCount(0);
 await page.goto(`${NAV_ORIGIN}${base}/enroll?visitor`);
 await expect(page.getByLabel('Class',{exact:true})).toHaveValue('00000000-0000-4000-8000-000000000101');
});
test('dictionary filters language and Bahasa search, links martial art About and keeps class logos left',async({page},info)=>{
 await page.goto(`${NAV_ORIGIN}${base}/dictionary`);await expect(page.getByRole('article')).toHaveCount(2);
 await page.getByRole('button',{name:'Japanese',exact:true}).click();await expect(page.getByRole('article')).toHaveCount(1);await expect(page.getByRole('article')).toContainText('romaji fixture');
 await page.getByRole('button',{name:'Chinese',exact:true}).click();await expect(page.getByRole('article')).toHaveCount(1);await expect(page.getByRole('article')).toContainText('pinyin fixture');
 await page.getByRole('searchbox',{name:'Search dictionary'}).fill('nothing');await expect(page.getByRole('article')).toHaveCount(0);
 await page.getByRole('button',{name:'Clear',exact:true}).click();await expect(page.getByRole('article')).toHaveCount(1);
 await expect(page.getByRole('article').getByRole('link',{name:'Aikido'})).toHaveAttribute('href',base+'/about');
 const button=page.getByRole('button',{name:'Aikido',exact:true});const positions=await button.evaluate(e=>{const image=e.querySelector('img')!,span=e.querySelector('span')!;return {image:image.getBoundingClientRect().left,text:span.getBoundingClientRect().left};});expect(positions.image).toBeLessThan(positions.text);
 await expect(page.getByRole('button',{name:'Add entry',exact:true})).toHaveCount(0);
 expect(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth)).toBe(true);await page.screenshot({path:info.outputPath('dictionary.png'),fullPage:true});
});
test('load failure never shows enrollment actions and can retry',async({page})=>{
 await page.goto(`${NAV_ORIGIN}${base}/about?fail`);await expect(page.getByRole('alert')).toBeVisible();await expect(page.getByRole('link',{name:'Enroll in Class'})).toHaveCount(0);
 await page.evaluate(()=>{window.__classLearning.fail=false;});await page.getByRole('button',{name:'Retry class information'}).click();await expect(page.getByRole('heading',{name:'About Aikido'})).toBeVisible();
});

test('an administrator without enrollment can discover and open dictionary management',async({page})=>{
 await page.goto(`${NAV_ORIGIN}${base}/about?admin&visitor`);
 await expect(page.getByRole('link',{name:'Manage dictionary',exact:true})).toHaveAttribute('href',base+'/dictionary');
 await expect(page.getByRole('link',{name:'Class Wall',exact:true})).toHaveCount(0);
 await expect(page.getByRole('link',{name:'Enroll in Class',exact:true})).toBeVisible();
 // Preserve the synthetic actor when opening the route in this standalone fixture.
 await page.goto(`${NAV_ORIGIN}${base}/dictionary?admin&visitor`);
 await expect(page.getByRole('button',{name:'Add entry',exact:true})).toBeVisible();
 await expect(page.getByRole('article')).toHaveCount(2);
 await expect(page.getByRole('button',{name:'Taijiquan',exact:true})).toBeVisible();
});

test('administrator saves a draft, publishes and archives it, and retains edits after a revision conflict',async({page})=>{
 await page.goto(`${NAV_ORIGIN}${base}/dictionary?admin`);
 await page.getByRole('button',{name:'Add entry',exact:true}).click();
 await page.getByLabel('Japanese kanji / kana',{exact:true}).fill('新しい fixture');
 await page.getByLabel('Romaji',{exact:true}).fill('new pronunciation');
 await page.getByLabel('Bahasa Indonesia translation',{exact:true}).fill('Terjemahan baru');
 await page.getByRole('button',{name:'Save entry',exact:true}).click();
 await expect(page.getByRole('heading',{name:'New dictionary entry',exact:true})).toHaveCount(0);
 await expect(page.getByRole('article')).toHaveCount(2);
 await page.getByLabel('Include drafts and archived entries').check();
 const created=page.getByRole('article').filter({has:page.getByRole('heading',{name:'新しい fixture',exact:true})});
 await expect(created).toContainText('draft');
 await created.getByRole('button',{name:'Edit entry',exact:true}).click();
 await expect(page.getByLabel('Status',{exact:true})).toHaveValue('draft');
 await page.getByLabel('Status',{exact:true}).selectOption('published');
 await page.getByRole('button',{name:'Save entry',exact:true}).click();
 await expect(created).toContainText('published');
 await page.getByLabel('Include drafts and archived entries').uncheck();
 await expect(page.getByRole('article')).toHaveCount(3);
 await created.getByRole('button',{name:'Edit entry',exact:true}).click();
 await page.getByLabel('Bahasa Indonesia translation',{exact:true}).fill('Unsaved conflicting translation');
 await page.evaluate(()=>{window.__classLearning.conflictNextSave=true;});
 await page.getByRole('button',{name:'Save entry',exact:true}).click();
 await expect(page.getByRole('alert')).toContainText('Entry could not be saved');
 await expect(page.getByLabel('Bahasa Indonesia translation',{exact:true})).toHaveValue('Unsaved conflicting translation');
 await expect(created).toContainText('Terjemahan baru');
 await expect(created).not.toContainText('Unsaved conflicting translation');
 await page.getByRole('button',{name:'Cancel',exact:true}).click();
 await page.getByRole('searchbox',{name:'Search dictionary'}).fill('fixture');
 await created.getByRole('button',{name:'Edit entry',exact:true}).click();
 await page.getByLabel('Status',{exact:true}).selectOption('archived');
 await page.getByRole('button',{name:'Save entry',exact:true}).click();
 await expect(page.getByRole('article')).toHaveCount(2);
 await page.getByLabel('Include drafts and archived entries').check();
 await expect(created).toContainText('archived');
 const writes=await page.evaluate(()=>window.__classLearning.calls.filter(c=>c.name==='save_class_dictionary_entry'));
 expect(writes.at(-1)?.args.entry_status).toBe('archived');
});

test('a late filter response cannot replace the latest dictionary language',async({page})=>{
 await page.goto(`${NAV_ORIGIN}${base}/dictionary`);
 await expect(page.getByRole('article')).toHaveCount(2);
 await page.evaluate(()=>{window.__classLearning.holdNextDictionary=true;});
 await page.getByRole('button',{name:'Japanese',exact:true}).click();
 await expect.poll(()=>page.evaluate(()=>window.__classLearning.pendingDictionary)).toBe(1);
 await page.getByRole('button',{name:'Chinese',exact:true}).click();
 await expect(page.getByRole('article')).toHaveCount(1);
 await expect(page.getByRole('article')).toContainText('pinyin fixture');
 await page.evaluate(()=>window.__classLearning.releaseDictionary());
 await expect.poll(()=>page.evaluate(()=>window.__classLearning.pendingDictionary)).toBe(0);
 await expect(page.getByRole('article')).toHaveCount(1);
 await expect(page.getByRole('article')).toContainText('pinyin fixture');
 await expect(page.getByRole('button',{name:'Chinese',exact:true})).toHaveAttribute('aria-pressed','true');
});

test('a late pagination response cannot append entries after filters change',async({page})=>{
 await page.goto(`${NAV_ORIGIN}${base}/dictionary`);
 await expect(page.getByRole('article')).toHaveCount(2);
 await page.evaluate(()=>{window.__classLearning.pageSize=1;});
 await page.getByRole('searchbox',{name:'Search dictionary'}).fill('fixture');
 await expect(page.getByRole('article')).toHaveCount(1);
 await expect(page.getByRole('button',{name:'Load more',exact:true})).toBeVisible();
 await page.evaluate(()=>{window.__classLearning.holdNextDictionary=true;});
 await page.getByRole('button',{name:'Load more',exact:true}).click();
 await expect.poll(()=>page.evaluate(()=>window.__classLearning.pendingDictionary)).toBe(1);
 await page.getByRole('button',{name:'Japanese',exact:true}).click();
 await expect(page.getByRole('article')).toContainText('romaji fixture');
 await page.evaluate(()=>window.__classLearning.releaseDictionary());
 await expect.poll(()=>page.evaluate(()=>window.__classLearning.pendingDictionary)).toBe(0);
 await expect(page.getByRole('article')).toHaveCount(1);
 await expect(page.getByRole('article')).toContainText('romaji fixture');
 await expect(page.getByRole('button',{name:'Load more',exact:true})).toHaveCount(0);
 const pageCalls=await page.evaluate(()=>window.__classLearning.calls.filter(c=>c.name==='get_class_dictionary'&&c.args.before_id));
 expect(pageCalls).toHaveLength(1);
 expect(pageCalls[0].args.before_id).toBe('00000000-0000-4000-8000-000000000301');
});
