import {test,expect} from './fixtures';
import {NAV_ORIGIN} from '../../scripts/browser-smoke-config.mjs';

test('wall email controls are compact, default off and save only an explicit choice',async({page},testInfo)=>{
 await page.goto(`${NAV_ORIGIN}/wall-email-preferences`);
 const toggle=page.getByRole('checkbox',{name:'Allow wall activity emails'});
 await expect(toggle).not.toBeVisible();
 await page.getByText('Wall email notifications',{exact:true}).click();
 await expect(toggle).not.toBeChecked();
 await expect(page.getByText('private@example.invalid',{exact:true})).toHaveCount(0);
 await expect(page.getByText(/delivery is not yet enabled. You can save/)).toBeVisible();
 await toggle.check();await page.getByRole('button',{name:'Save email preference',exact:true}).click();
 await expect(page.getByText('Email preference saved. Wall email delivery is not yet enabled.',{exact:true})).toBeVisible();
 expect(await page.evaluate(()=>window.__wallEmailPreferenceFixture.calls.filter(c=>c.name==='save_my_wall_email_preference').map(c=>c.args))).toEqual([{enable_email:true,expected_version:0}]);
 expect(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth)).toBe(true);
 await page.screenshot({path:testInfo.outputPath('wall-email-preference.png'),fullPage:true});
 await toggle.uncheck();await page.getByRole('button',{name:'Save email preference',exact:true}).click();
 await expect(toggle).not.toBeChecked();await expect(page.getByRole('button',{name:'Save email preference',exact:true})).toBeDisabled();
 expect(await page.evaluate(()=>window.__wallEmailPreferenceFixture.saved.enabled)).toBe(false);
});

test('unverified email cannot opt in while a paused choice can still opt out',async({page})=>{
 await page.goto(`${NAV_ORIGIN}/wall-email-preferences?unverified`);await page.getByText('Wall email notifications',{exact:true}).click();
 await expect(page.getByRole('checkbox')).toBeDisabled();await expect(page.getByRole('checkbox')).not.toBeChecked();
 await page.goto(`${NAV_ORIGIN}/wall-email-preferences?paused`);await page.getByText('Wall email notifications',{exact:true}).click();
 await expect(page.getByRole('checkbox')).toBeChecked();await expect(page.getByRole('checkbox')).toBeEnabled();
 await page.getByRole('checkbox').uncheck();await page.getByRole('button',{name:'Save email preference',exact:true}).click();
 await expect(page.getByText(/Email preference saved/)).toBeVisible();await expect(page.getByRole('checkbox')).toBeDisabled();
});

test('lost save response freezes edits until reload without sending a second save',async({page})=>{
 await page.goto(`${NAV_ORIGIN}/wall-email-preferences`);await page.getByText('Wall email notifications',{exact:true}).click();
 await page.getByRole('checkbox').check();await page.evaluate(()=>{window.__wallEmailPreferenceFixture.loseResponse=true;});
 await page.getByRole('button',{name:'Save email preference',exact:true}).click();
 await expect(page.getByRole('alert')).toContainText('Could not confirm');await expect(page.getByRole('checkbox')).toBeDisabled();
 await page.getByRole('button',{name:'Reload email settings'}).click();await expect(page.getByRole('checkbox')).toBeChecked();await expect(page.getByRole('checkbox')).toBeEnabled();
 expect(await page.evaluate(()=>window.__wallEmailPreferenceFixture.calls.filter(c=>c.name==='save_my_wall_email_preference').length)).toBe(1);
});

test('stale version and malformed load require reconciliation before editing',async({page})=>{
 await page.goto(`${NAV_ORIGIN}/wall-email-preferences?fail`);await page.getByText('Wall email notifications',{exact:true}).click();
 await expect(page.getByRole('alert')).toBeVisible();await expect(page.getByRole('checkbox')).toHaveCount(0);
 await page.evaluate(()=>{window.__wallEmailPreferenceFixture.fail=false;window.__wallEmailPreferenceFixture.malformed=true;});
 await page.getByRole('button',{name:'Reload email settings'}).click();await expect(page.getByRole('alert')).toBeVisible();await expect(page.getByRole('checkbox')).toHaveCount(0);
 await page.evaluate(()=>{window.__wallEmailPreferenceFixture.malformed=false;});await page.getByRole('button',{name:'Reload email settings'}).click();
 await page.getByRole('checkbox').check();await page.evaluate(()=>{window.__wallEmailPreferenceFixture.saved.version=2;});
 await page.getByRole('button',{name:'Save email preference',exact:true}).click();await expect(page.getByRole('alert')).toBeVisible();
 await page.getByRole('button',{name:'Reload email settings'}).click();await expect(page.getByRole('checkbox')).not.toBeChecked();
 await page.getByRole('checkbox').check();await page.getByRole('button',{name:'Save email preference',exact:true}).click();
 await expect(page.getByText(/Email preference saved/)).toBeVisible();expect(await page.evaluate(()=>window.__wallEmailPreferenceFixture.saved.version)).toBe(3);
});

test('a newly verified address needs an explicit confirmation of the paused choice',async({page})=>{
 await page.goto(`${NAV_ORIGIN}/wall-email-preferences?paused`);await page.getByText('Wall email notifications',{exact:true}).click();
 await expect(page.getByRole('checkbox')).toBeChecked();
 await page.evaluate(()=>{window.__wallEmailPreferenceFixture.saved.can_enable=true;});
 await page.getByRole('button',{name:'Reload email settings'}).click();await expect(page.getByText(/Save again to confirm/)).toBeVisible();
 await page.getByRole('button',{name:'Save email preference',exact:true}).click();
 await expect(page.getByText(/Email preference saved/)).toBeVisible();expect(await page.evaluate(()=>window.__wallEmailPreferenceFixture.saved.effective)).toBe(true);
});
