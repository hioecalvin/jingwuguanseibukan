import {test,expect} from './fixtures';
import {NAV_ORIGIN} from '../../scripts/browser-smoke-config.mjs';
import type {Page} from '@playwright/test';
import sharp from 'sharp';
let samplePhoto:Buffer;
test.beforeAll(async()=>{samplePhoto=await sharp({create:{width:600,height:400,channels:3,background:'blue'}}).png().toBuffer();});
const id=(n:number)=>`00000000-0000-4000-8000-${String(n).padStart(12,'0')}`;
async function fill(page:Page){
 await page.getByRole('checkbox',{name:'Chushin · Aikido',exact:true}).check();
 await page.getByLabel('Title',{exact:true}).fill('Historical seminar');
 await page.getByLabel('Event details',{exact:true}).fill('Shared practice.');
 await page.getByLabel('Event date',{exact:true}).fill('2020-06-07');
}
test('publisher loads approved context, pages/searches tags and removes out-of-scope selections',async({page})=>{
 await page.goto(`${NAV_ORIGIN}/wall-publisher`);await fill(page);
 await expect(page.getByText('Publish or correct an instructor appointment',{exact:true})).toHaveCount(0);
 await page.getByRole('checkbox',{name:'JS-0008 · Zed Unclaimed'}).check();
 await page.getByRole('button',{name:'Load more members'}).click();
 await expect(page.getByRole('checkbox',{name:'JS-0009 · Cara Paged'})).toBeVisible();
 await page.getByLabel('Find member by name or JS ID').fill('Alice');
 await expect(page.getByRole('checkbox',{name:'JS-0009 · Cara Paged'})).toHaveCount(0);
 await expect(page.getByRole('checkbox',{name:'JS-0008 · Zed Unclaimed'})).toBeChecked();
 await expect(page.getByLabel('Members available to tag').getByRole('checkbox').first()).toHaveAccessibleName('JS-0008 · Zed Unclaimed');
 await page.getByRole('checkbox',{name:'Chushin · Karate',exact:true}).check();
 await page.getByRole('checkbox',{name:'Chushin · Aikido',exact:true}).uncheck();
 await expect(page.getByRole('checkbox',{name:'JS-0008 · Zed Unclaimed'})).toHaveCount(0);
 await page.getByRole('button',{name:'Publish wall post'}).click();
 await expect(page.getByText('Posted to the selected walls.')).toBeVisible();
 const calls=await page.evaluate(()=>window.__wallPublisherFixture.calls);
 expect(calls.some(call=>call.name==='get_wall_tag_candidates'&&call.args.after_id===id(8))).toBe(true);
 expect(calls.find(call=>call.name==='publish_wall_post')?.args).toMatchObject({tagged_member_ids:[],selected_scopes:[{classId:id(102),dojoId:id(202)}]});
});
test('older search response cannot replace newer results',async({page})=>{
 await page.goto(`${NAV_ORIGIN}/wall-publisher`);await fill(page);
 await page.getByLabel('Find member by name or JS ID').fill('old');
 await expect.poll(()=>page.evaluate(()=>window.__wallPublisherFixture.calls.some(call=>call.args.search_text==='old'))).toBe(true);
 await page.getByLabel('Find member by name or JS ID').fill('new');
 await expect(page.getByRole('checkbox',{name:'JS-0011 · New Match'})).toBeVisible();
 await page.waitForTimeout(500);
 await expect(page.getByRole('checkbox',{name:'JS-0010 · Old Match'})).toHaveCount(0);
 await expect(page.getByRole('checkbox',{name:'JS-0011 · New Match'})).toBeVisible();
});
test('photos upload privately and lost publication response retries the exact locked payload',async({page},testInfo)=>{
 await page.goto(`${NAV_ORIGIN}/wall-publisher`);await fill(page);
 await page.getByRole('checkbox',{name:'JS-0008 · Zed Unclaimed'}).check();
 await page.getByLabel('Photos (optional, up to 6)').setInputFiles({name:'event.png',mimeType:'image/png',buffer:samplePhoto});
 await expect(page.getByRole('img',{name:'Selected photo 1'})).toBeVisible();
 await expect.poll(()=>page.getByRole('img',{name:'Selected photo 1'}).evaluate((img:HTMLImageElement)=>img.naturalWidth)).toBe(600);
 expect(await page.evaluate(()=>document.documentElement.scrollWidth<=window.innerWidth)).toBe(true);
 await page.screenshot({path:testInfo.outputPath('wall-publisher.png'),fullPage:true});
 await page.evaluate(()=>{window.__wallPublisherFixture.publishFail=true;});
 await page.getByRole('button',{name:'Publish wall post'}).click();
 await expect(page.getByRole('alert')).toContainText('your draft is still here');
 await expect(page.getByLabel('Title',{exact:true})).toBeDisabled();
 await page.evaluate(()=>{window.__wallPublisherFixture.publishFail=false;});
 await page.getByRole('button',{name:'Retry publication'}).click();
 await expect(page.getByText('Posted to the selected walls.')).toBeVisible();
 const state=await page.evaluate(()=>window.__wallPublisherFixture);
 const calls=state.calls.filter(call=>call.name==='publish_wall_post');
 expect(calls).toHaveLength(2);expect(calls[0].args).toEqual(calls[1].args);
 expect(state.uploads).toHaveLength(1);
 expect(state.uploads[0].requestId).toBe(calls[0].args.request_id);
 expect(JSON.parse(state.uploads[0].scopes!)).toEqual([{classId:id(101),dojoId:id(201)}]);
 expect(calls[0].args).toMatchObject({post_title:'Historical seminar',post_body:'Shared practice.',event_date:'2020-06-07',event_time:null,tagged_member_ids:[id(8)]});
 expect(calls[0].args.photo_paths).toHaveLength(1);
});
test('ordinary and instructor contexts expose no composer or member candidates',async({page})=>{
 for(const role of ['member','instructor']){
  await page.goto(`${NAV_ORIGIN}/wall-publisher?role=${role}`);
  await expect(page.getByText('Checking wall publishing access…')).toHaveCount(0);
  await expect(page.getByRole('button',{name:'Publish wall post'})).toHaveCount(0);
  expect(await page.evaluate(()=>window.__wallPublisherFixture.calls.map(call=>call.name))).toEqual(['get_wall_publishing_context']);
 }
});
test('context and member failures are retryable and never enable empty-scope publication',async({page})=>{
 await page.goto(`${NAV_ORIGIN}/wall-publisher?fail`);
 await expect(page.getByRole('alert')).toContainText('Wall publishing could not be loaded');
 await expect(page.getByRole('button',{name:'Publish wall post'})).toHaveCount(0);
 await page.evaluate(()=>{window.__wallPublisherFixture.contextFail=false;window.__wallPublisherFixture.tagFail=true;});
 await page.getByRole('button',{name:'Retry publishing access'}).click();
 await expect(page.getByRole('button',{name:'Publish wall post'})).toBeDisabled();
 await fill(page);await expect(page.getByRole('alert')).toContainText('Members could not be loaded');
 await page.evaluate(()=>{window.__wallPublisherFixture.tagFail=false;});
 await page.getByRole('button',{name:'Retry member search'}).click();
 await expect(page.getByRole('checkbox',{name:'JS-0008 · Zed Unclaimed'})).toBeVisible();
});
test('upload failure stops publication and keeps draft and request identity',async({page})=>{
 await page.goto(`${NAV_ORIGIN}/wall-publisher`);await fill(page);
 await page.getByLabel('Photos (optional, up to 6)').setInputFiles({name:'event.png',mimeType:'image/png',buffer:samplePhoto});
 await page.evaluate(()=>{window.__wallPublisherFixture.uploadFail=true;});
 await page.getByRole('button',{name:'Publish wall post'}).click();
 await expect(page.getByRole('alert')).toContainText('your draft is still here');
 expect(await page.evaluate(()=>window.__wallPublisherFixture.calls.filter(call=>call.name==='publish_wall_post'))).toHaveLength(0);
 await page.evaluate(()=>{window.__wallPublisherFixture.uploadFail=false;});
 await page.getByRole('button',{name:'Retry publication'}).click();
 await expect(page.getByText('Posted to the selected walls.')).toBeVisible();
 const uploads=await page.evaluate(()=>window.__wallPublisherFixture.uploads);
 expect(uploads).toHaveLength(2);expect(uploads[0].requestId).toBe(uploads[1].requestId);
});

test('identical returned photo paths are attached only once and malformed publication never reports success',async({page})=>{
 await page.goto(`${NAV_ORIGIN}/wall-publisher`);await fill(page);
 await page.getByLabel('Photos (optional, up to 6)').setInputFiles([{name:'one.png',mimeType:'image/png',buffer:samplePhoto},{name:'two.png',mimeType:'image/png',buffer:samplePhoto}]);
 await page.evaluate(()=>{window.__wallPublisherFixture.malformedPost=true;});
 await page.getByRole('button',{name:'Publish wall post'}).click();
 await expect(page.getByRole('alert')).toContainText('could not be confirmed');
 await expect(page.getByText('Posted to the selected walls.')).toHaveCount(0);
 expect(await page.evaluate(()=>window.__wallPublisherFixture.calls.find(call=>call.name==='publish_wall_post')?.args.photo_paths)).toHaveLength(1);
});
