import {test,expect} from './fixtures';
import {NAV_ORIGIN} from '../../scripts/browser-smoke-config.mjs';
import type {Page} from '@playwright/test';
async function fill(page:Page){
 await page.getByRole('checkbox',{name:'Chushin · Aikido',exact:true}).check();
 await page.getByLabel('Title',{exact:true}).fill('Past training seminar');
 await page.getByLabel('Event details',{exact:true}).fill('A shared training event.');
 await page.getByLabel('Event date',{exact:true}).fill('2020-06-07');
 await page.getByLabel('Event time (optional)',{exact:true}).fill('14:30');
}
test('admin composes historical event using actual date/time and permanent unclaimed-member ID',async({page})=>{
 await page.goto(`${NAV_ORIGIN}/wall-composer`);await fill(page);
 await expect(page.getByLabel('Photos (optional, up to 6)',{exact:true})).toHaveCount(0);
 await page.getByRole('checkbox',{name:'JS-0008 · Zed Unclaimed'}).check();
 await expect(page.getByText('Historical event: appears on the selected walls without a new Home Feed post or notification.')).toBeVisible();
 await page.getByRole('button',{name:'Publish wall post'}).click();
 await expect(page.getByText('Posted to the selected walls.')).toBeVisible();
 const drafts=await page.evaluate(()=>window.__wallComposerFixture.submissions);
 expect(drafts).toHaveLength(1);expect(drafts[0]).toMatchObject({eventDate:'2020-06-07',eventTime:'14:30',taggedMemberIds:['00000000-0000-4000-8000-000000000008']});
 expect(drafts[0].scopes).toEqual([{classId:'00000000-0000-4000-8000-000000000101',dojoId:'00000000-0000-4000-8000-000000000201'}]);
 expect(drafts[0].requestId).toMatch(/^[a-f0-9-]{36}$/);
 expect(drafts[0].images).toEqual([]);
});
test('selected tags stay on top during search and disappear when their only selected scope is removed',async({page})=>{
 await page.goto(`${NAV_ORIGIN}/wall-composer`);await fill(page);
 await page.getByRole('checkbox',{name:'JS-0008 · Zed Unclaimed'}).check();
 const tags=page.getByLabel('Members available to tag');
 await expect(tags.getByRole('checkbox').first()).toHaveAccessibleName('JS-0008 · Zed Unclaimed');
 await page.getByLabel('Find member by name or JS ID').fill('Alice');
 await expect(tags.getByRole('checkbox')).toHaveCount(2);
 await page.getByRole('checkbox',{name:'Chushin · Karate',exact:true}).check();
 await page.getByRole('checkbox',{name:'Chushin · Aikido',exact:true}).uncheck();
 await page.getByLabel('Find member by name or JS ID').fill('');
 await expect(tags.getByRole('checkbox')).toHaveCount(1);await expect(tags.getByRole('checkbox')).toHaveAccessibleName('JS-0003 · Bob Sample');
 await page.getByRole('button',{name:'Publish wall post'}).click();await expect(page.getByText('Posted to the selected walls.')).toBeVisible();
 expect(await page.evaluate(()=>window.__wallComposerFixture.submissions[0].taggedMemberIds)).toEqual([]);
});
test('uncertain response preserves draft and uses the same request ID for an unchanged retry',async({page})=>{
 await page.goto(`${NAV_ORIGIN}/wall-composer`);await fill(page);
 await page.evaluate(()=>{window.__wallComposerFixture.fail=true;});
 await page.getByRole('button',{name:'Publish wall post'}).click();await expect(page.getByRole('alert')).toContainText('your draft is still here');
 await expect(page.getByLabel('Title',{exact:true})).toHaveValue('Past training seminar');
 await expect(page.getByLabel('Title',{exact:true})).toBeDisabled();
 await expect(page.getByRole('checkbox',{name:'Chushin · Aikido',exact:true})).toBeDisabled();
 await page.evaluate(()=>{window.__wallComposerFixture.fail=false;});await page.getByRole('button',{name:'Retry publication'}).click();await expect(page.getByText('Posted to the selected walls.')).toBeVisible();
 const ids=await page.evaluate(()=>window.__wallComposerFixture.submissions.map(draft=>draft.requestId));expect(ids).toHaveLength(2);expect(ids[0]).toBe(ids[1]);
 const drafts=await page.evaluate(()=>window.__wallComposerFixture.submissions);expect(drafts[0]).toEqual(drafts[1]);
});
test('ordinary member and instructor see no publisher; Dojo Admin sees only assigned scopes',async({page})=>{
 for(const role of ['member','instructor']){await page.goto(`${NAV_ORIGIN}/wall-composer?role=${role}`);await expect(page.getByRole('heading',{name:'Community wall preview'})).toBeVisible();await expect(page.getByRole('button',{name:'Publish wall post'})).toHaveCount(0);}
 await page.goto(`${NAV_ORIGIN}/wall-composer`);await expect(page.getByRole('checkbox',{name:'Kagami · Aikido'})).toHaveCount(0);
 await page.goto(`${NAV_ORIGIN}/wall-composer?role=superadmin`);await expect(page.getByRole('checkbox',{name:'Kagami · Aikido'})).toBeVisible();
});
test('future date is blocked and unknown event time remains blank',async({page})=>{
 await page.goto(`${NAV_ORIGIN}/wall-composer`);await fill(page);
 await page.getByLabel('Event date',{exact:true}).fill('2026-11-14');await expect(page.getByRole('button',{name:'Publish wall post'})).toBeDisabled();
 await page.getByLabel('Event date',{exact:true}).fill('2020-06-07');await page.getByLabel('Event time (optional)',{exact:true}).fill('');
 await page.getByRole('button',{name:'Publish wall post'}).click();await expect(page.getByText('Posted to the selected walls.')).toBeVisible();
 expect(await page.evaluate(()=>window.__wallComposerFixture.submissions[0].eventTime)).toBeNull();
});
