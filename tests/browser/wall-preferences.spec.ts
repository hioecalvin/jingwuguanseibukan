import {test,expect} from './fixtures';
import {NAV_ORIGIN} from '../../scripts/browser-smoke-config.mjs';

test('birthdays default off, explicit owner choice saves and exposes no DOB',async({page},testInfo)=>{
 await page.goto(`${NAV_ORIGIN}/wall-preferences`);
 const checkbox=page.getByRole('checkbox',{name:'Allow my birthday celebration'});
 await expect(checkbox).not.toBeChecked();await expect(checkbox).toBeEnabled();
 await expect(page.getByText('2000-01-01',{exact:true})).toHaveCount(0);
 await checkbox.check();await page.getByRole('button',{name:'Save celebration preference',exact:true}).click();
 await expect(page.getByText('Celebration preference saved.',{exact:true})).toBeVisible();
 expect(await page.evaluate(()=>window.__wallPreferenceFixture.calls.filter(c=>c.name==='save_my_wall_preferences').map(c=>c.args))).toEqual([{enable_birthday:true,expected_version:0}]);
 expect(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth)).toBe(true);
 await page.screenshot({path:testInfo.outputPath('birthday-preferences.png'),fullPage:true});
 await checkbox.uncheck();await page.getByRole('button',{name:'Save celebration preference',exact:true}).click();
 await expect(page.getByText('Celebration preference saved.',{exact:true})).toBeVisible();
 expect(await page.evaluate(()=>window.__wallPreferenceFixture.saved.birthday_enabled)).toBe(false);
});

test('minors cannot self-enable and an ineligible existing opt-in can still be turned off',async({page})=>{
 await page.goto(`${NAV_ORIGIN}/wall-preferences?minor`);
 await expect(page.getByRole('checkbox')).toBeDisabled();await expect(page.getByRole('checkbox')).not.toBeChecked();
 await expect(page.getByText(/guardian approval is supported/)).toBeVisible();
 await page.goto(`${NAV_ORIGIN}/wall-preferences?paused`);
 await expect(page.getByRole('checkbox')).toBeChecked();await expect(page.getByRole('checkbox')).toBeEnabled();
 await page.getByRole('checkbox').uncheck();await page.getByRole('button',{name:'Save celebration preference',exact:true}).click();
 await expect(page.getByText('Celebration preference saved.',{exact:true})).toBeVisible();await expect(page.getByRole('checkbox')).not.toBeChecked();
});

test('uncertain save freezes changes until reload reconciles the actual saved preference',async({page})=>{
 await page.goto(`${NAV_ORIGIN}/wall-preferences`);
 await page.getByRole('checkbox').check();await page.evaluate(()=>{window.__wallPreferenceFixture.loseResponse=true;});
 await page.getByRole('button',{name:'Save celebration preference',exact:true}).click();
 await expect(page.getByRole('alert')).toContainText('Could not confirm');await expect(page.getByRole('checkbox')).toBeDisabled();
 await page.getByRole('button',{name:'Reload settings'}).click();await expect(page.getByRole('checkbox')).toBeChecked();await expect(page.getByRole('checkbox')).toBeEnabled();
 expect(await page.evaluate(()=>window.__wallPreferenceFixture.calls.filter(c=>c.name==='save_my_wall_preferences').length)).toBe(1);
});

test('stale update cannot overwrite another choice and reload adopts current version',async({page})=>{
 await page.goto(`${NAV_ORIGIN}/wall-preferences`);await page.getByRole('checkbox').check();
 await page.evaluate(()=>{window.__wallPreferenceFixture.saved.version=2;});
 await page.getByRole('button',{name:'Save celebration preference',exact:true}).click();await expect(page.getByRole('alert')).toBeVisible();
 await page.getByRole('button',{name:'Reload settings'}).click();await expect(page.getByRole('checkbox')).not.toBeChecked();
 await page.getByRole('checkbox').check();await page.getByRole('button',{name:'Save celebration preference',exact:true}).click();
 await expect(page.getByText('Celebration preference saved.',{exact:true})).toBeVisible();
 expect(await page.evaluate(()=>window.__wallPreferenceFixture.saved.version)).toBe(3);
});

test('load failures and malformed preferences show no editable consent until successful reload',async({page})=>{
 await page.goto(`${NAV_ORIGIN}/wall-preferences?fail`);await expect(page.getByRole('alert')).toBeVisible();await expect(page.getByRole('checkbox')).toHaveCount(0);
 await page.evaluate(()=>{window.__wallPreferenceFixture.fail=false;window.__wallPreferenceFixture.malformed=true;});
 await page.getByRole('button',{name:'Reload settings'}).click();await expect(page.getByRole('alert')).toBeVisible();await expect(page.getByRole('checkbox')).toHaveCount(0);
 await page.evaluate(()=>{window.__wallPreferenceFixture.malformed=false;});
 await page.getByRole('button',{name:'Reload settings'}).click();await expect(page.getByRole('checkbox')).toBeEnabled();
});

test('a corrected birth date requires a fresh explicit confirmation',async({page})=>{
 await page.goto(`${NAV_ORIGIN}/wall-preferences?paused`);
 await expect(page.getByRole('checkbox')).toBeChecked();
 await page.evaluate(()=>{window.__wallPreferenceFixture.saved.can_enable_birthday=true;});
 await page.getByRole('button',{name:'Reload settings'}).click();
 await expect(page.getByText(/Save again to confirm/)).toBeVisible();
 await page.getByRole('button',{name:'Save celebration preference',exact:true}).click();
 await expect(page.getByText('Celebration preference saved.',{exact:true})).toBeVisible();
 expect(await page.evaluate(()=>window.__wallPreferenceFixture.saved.effective_birthday)).toBe(true);
});
