import {test,expect} from './fixtures';
import {NAV_ORIGIN} from '../../scripts/browser-smoke-config.mjs';
for(const kind of ['Class','Dojo']){
 test(kind+' wall groups by month and filters enrollments and past events',async({page},info)=>{
  await page.goto(NAV_ORIGIN+(kind==='Class'?'/my-class/00000000-0000-4000-8000-000000000101/timeline':'/community-feed?timeline'));
  const wall=page.getByRole('region',{name:kind+' wall',exact:true});
  await expect(wall.getByText('February 2026')).toBeVisible();
  await expect(wall.getByText('12:30 WIB')).toBeVisible();
  await wall.getByRole('button',{name:'Load more'}).click();
  await expect(wall.getByText('January 2026')).toBeVisible();
  await expect(wall.getByRole('article')).toHaveCount(2);
  await expect(wall.getByText('Joined Aikido at Chushin.')).toBeVisible();
  expect(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth)).toBe(true);
  await page.screenshot({path:info.outputPath('timeline.png'),fullPage:true});
  await wall.getByRole('button',{name:'Enrollments'}).click();
  await expect(wall.getByText('Sample Member')).toBeVisible();
  await expect(wall.getByText('Winter seminar')).toHaveCount(0);
  await wall.getByRole('button',{name:'Past events'}).click();
  await expect(wall.getByText('Winter seminar')).toBeVisible();
  await expect(wall.getByText('Sample Member')).toHaveCount(0);
  await wall.getByRole('button',{name:'Posts',exact:true}).click();
  await expect(wall.getByText('No posts yet.')).toBeVisible();
 });
}
