import {test,expect} from './fixtures';
import {NAV_ORIGIN} from '../../scripts/browser-smoke-config.mjs';

for (const role of ['member','admin','instructor','super_admin']) {
 for (const memberView of [false,true]) {
 test(`training shortcut remains disabled for ${role}, member view ${memberView}`,async({page})=>{
  await page.goto(`${NAV_ORIGIN}/dashboard-fixture?role=${role}${memberView?'&member-view':''}`);
  await expect(page.getByRole('heading',{name:role==='member'||memberView?/Welcome,/:/Admin Dashboard/})).toBeVisible();
  const action=page.getByRole('button',{name:/Training Session/});
  await expect(action).toHaveCount(0);
 });
 }
}
