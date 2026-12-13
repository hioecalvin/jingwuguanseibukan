import {test,expect} from './fixtures';
import {NAV_ORIGIN} from '../../scripts/browser-smoke-config.mjs';
import sharp from 'sharp';
const photo={name:'wallpaper.png',mimeType:'image/png',buffer:Buffer.alloc(0)};
test.beforeAll(async()=>{photo.buffer=await sharp({create:{width:600,height:400,channels:3,background:'#17445b'}}).png().toBuffer();});
// Browser interaction fixture only. Real image dimensions/content are tested at the server boundary.
test.beforeEach(async({page})=>{
 await page.route(`${NAV_ORIGIN}/api/account/wallpaper?*`,route=>route.fulfill({status:200,contentType:'image/png',body:photo.buffer,headers:{'Cache-Control':'private, no-store'}}));
});
test('owner previews, saves and removes photo; visitor sees saved image without upload controls',async({page},testInfo)=>{
 await page.goto(`${NAV_ORIGIN}/wall-appearance`);
 const wall=page.getByRole('region',{name:'Wall wallpaper',exact:true});
 await page.getByLabel('Wallpaper photo',{exact:true}).setInputFiles(photo);
 await expect(wall.locator('img')).toHaveAttribute('src',/^blob:/);
 await expect(page.getByText('Aikido · Chushin · 1st Dan',{exact:true})).toBeVisible();
 await page.getByRole('button',{name:'Save wallpaper',exact:true}).click();
 await expect(page.getByText('Wallpaper saved for your wall visitors.')).toBeVisible();
 await expect(wall.locator('img')).toHaveAttribute('src','/api/account/wallpaper?member=JS-DEMO-01&v=1');
 await page.getByRole('button',{name:'View as another member'}).click();
 await expect(page.getByLabel('Wallpaper photo',{exact:true})).toHaveCount(0);
 await expect(wall.locator('img')).toBeVisible();
 await expect.poll(()=>wall.locator('img').evaluate(image=>(image as HTMLImageElement).naturalWidth)).toBe(600);
 expect(await page.evaluate(()=>document.documentElement.scrollWidth<=window.innerWidth)).toBe(true);
 await page.screenshot({path:testInfo.outputPath('wallpaper-visitor.png'),fullPage:true});
 await page.getByRole('button',{name:'Return to my wall'}).click();
 await page.getByRole('button',{name:'Remove wallpaper',exact:true}).click();
 await expect(page.getByText('Wallpaper removed.',{exact:true})).toBeVisible();
 await expect(wall.locator('img')).toHaveCount(0);
 expect(await page.evaluate(()=>window.__wallAppearanceFixture.wallpaper)).toEqual({version:2,has_photo:false});
});
test('bad file is rejected locally, cancel preserves saved wallpaper, uncertain save retains selected photo',async({page})=>{
 await page.goto(`${NAV_ORIGIN}/wall-appearance`);
 await page.getByLabel('Wallpaper photo',{exact:true}).setInputFiles({name:'bad.svg',mimeType:'image/svg+xml',buffer:Buffer.from('<svg/>')});
 await expect(page.getByRole('alert')).toContainText('Choose a JPG');
 expect(await page.evaluate(()=>window.__wallAppearanceFixture.wallpaperChanges)).toBe(0);
 await page.getByLabel('Wallpaper photo',{exact:true}).setInputFiles(photo);
 await page.getByRole('button',{name:'Cancel photo'}).click();
 await expect(page.getByRole('region',{name:'Wall wallpaper',exact:true}).locator('img')).toHaveCount(0);
 await page.getByLabel('Wallpaper photo',{exact:true}).setInputFiles(photo);
 await page.evaluate(()=>{window.__wallAppearanceFixture.fail=true;});
 await page.getByRole('button',{name:'Save wallpaper',exact:true}).click();
 await expect(page.getByRole('alert')).toContainText('selected photo is still here');
 await expect(page.getByRole('region',{name:'Wall wallpaper',exact:true}).locator('img')).toHaveAttribute('src',/^blob:/);
 expect(await page.evaluate(()=>window.__wallAppearanceFixture.wallpaper.has_photo)).toBe(false);
});

test('disabled uploads hide the chooser but retain existing wallpaper and removal',async({page})=>{
 await page.goto(`${NAV_ORIGIN}/wall-appearance?uploads=disabled`);
 const wall=page.getByRole('region',{name:'Wall wallpaper',exact:true});
 await expect(page.getByLabel('Wallpaper photo',{exact:true})).toHaveCount(0);
 await expect(wall.locator('img')).toBeVisible();
 await expect(page.getByRole('button',{name:'Save wallpaper',exact:true})).toHaveCount(0);
 await page.getByRole('button',{name:'Remove wallpaper',exact:true}).click();
 await expect(wall.locator('img')).toHaveCount(0);
 expect(await page.evaluate(()=>window.__wallAppearanceFixture.wallpaperChanges)).toBe(1);
});
