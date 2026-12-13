import {test,expect} from './fixtures';
import {NAV_ORIGIN} from '../../scripts/browser-smoke-config.mjs';

test('Home shows one shared post and ordinary notice with safe content and bounded pagination',async({page},testInfo)=>{
 await page.goto(`${NAV_ORIGIN}/community-feed`);
 const home=page.getByRole('region',{name:'Home Feed',exact:true});
 await expect(home.getByRole('article')).toHaveCount(2);
 await expect(home.getByText('Safe <script>text only</script>',{exact:true})).toBeVisible();
 await home.getByRole('button',{name:'Load more posts',exact:true}).click();
 await expect(home.getByRole('article')).toHaveCount(3);
 await expect(home.getByRole('button',{name:'Load more posts',exact:true})).toHaveCount(0);
 const calls=await page.evaluate(()=>window.__communityFeedFixture.calls.filter(c=>c.name==='get_community_home_feed'));
 expect(calls[1].args.before_id).toBe('00000000-0000-4000-8000-000000000401');
 expect(calls[1].args.before_sort).toBe('2026-11-14T12:00:00');
 expect(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth)).toBe(true);
 await page.screenshot({path:testInfo.outputPath('community-feed.png'),fullPage:true});
});

test('shared likes and comments refresh the original post and remove lost visibility',async({page})=>{
 await page.goto(`${NAV_ORIGIN}/community-feed`);
 const home=page.getByRole('region',{name:'Home Feed',exact:true}),post=home.getByRole('article',{name:'Shared event 401',exact:true});
 await post.getByRole('button',{name:'Like · 0',exact:true}).click();
 await expect(post.getByRole('button',{name:'Liked · 1',exact:true})).toBeVisible();
 await post.getByRole('button',{name:'0 comments',exact:true}).click();
 await post.getByLabel('Add a comment',{exact:true}).fill('Shared thanks');
 await post.getByRole('button',{name:'Post comment',exact:true}).click();
 await expect(post.getByRole('button',{name:'1 comment',exact:true})).toBeVisible();
 await page.evaluate(()=>{window.__memberWallFixture.hidden=true;});
 await post.getByRole('button',{name:'Reload comments',exact:true}).click();
 await expect(post).toHaveCount(0);await expect(home.getByRole('article',{name:'School notice'})).toBeVisible();
});

test('load failure retries and page failure preserves existing content',async({page})=>{
 await page.goto(`${NAV_ORIGIN}/community-feed?fail`);
 const home=page.getByRole('region',{name:'Home Feed',exact:true});
 await expect(home.getByRole('alert')).toBeVisible();
 await page.evaluate(()=>{window.__communityFeedFixture.fail=false;});
 await home.getByRole('button',{name:'Retry posts'}).click();await expect(home.getByRole('article')).toHaveCount(2);
 await page.evaluate(()=>{window.__communityFeedFixture.moreFail=true;});
 await home.getByRole('button',{name:'Load more posts'}).click();await expect(home.getByRole('alert')).toBeVisible();await expect(home.getByRole('article')).toHaveCount(2);
 await page.evaluate(()=>{window.__communityFeedFixture.moreFail=false;});
 await home.getByRole('button',{name:'Load more posts'}).click();await expect(home.getByRole('article')).toHaveCount(3);
});

test('malformed identity fails closed without rendering a post',async({page})=>{
 await page.goto(`${NAV_ORIGIN}/community-feed?malformed`);
 const home=page.getByRole('region',{name:'Home Feed',exact:true});
 await expect(home.getByRole('alert')).toBeVisible();await expect(home.getByRole('article')).toHaveCount(0);
});

test('dojo class selection uses actual dojo scope and discards late previous responses',async({page})=>{
 await page.goto(`${NAV_ORIGIN}/community-feed?slow-dojo`);
 await expect.poll(()=>page.evaluate(()=>window.__communityFeedFixture.calls.some(c=>c.name==='get_dojo_wall_page'))).toBe(true);
 await page.getByRole('combobox',{name:'Wall class',exact:true}).selectOption({label:'Karate'});
 const dojo=page.getByRole('region',{name:'Dojo wall',exact:true});
 await expect(dojo.getByRole('article',{name:'Karate dojo event'})).toBeVisible();
 await page.evaluate(()=>window.__communityFeedFixture.release());
 await expect(dojo.getByRole('article')).toHaveCount(1);await expect(dojo.getByRole('article',{name:'Aikido dojo event'})).toHaveCount(0);
 expect(await page.evaluate(()=>window.__communityFeedFixture.calls.filter(c=>c.name==='get_dojo_wall_page').map(c=>c.args.target_dojo))).toEqual(['00000000-0000-4000-8000-000000000101','00000000-0000-4000-8000-000000000102']);
 await expect(dojo.getByText(/Historical event/)).toBeVisible();
});

test('Chushin and Zhongxin open one shared wall without separate class feeds',async({page},testInfo)=>{
 for(const alias of ['', '&zhongxin']){
  await page.goto(`${NAV_ORIGIN}/community-feed?shared-dojo${alias}`);
  const dojo=page.getByRole('region',{name:'Dojo wall',exact:true});
  await expect(dojo.getByRole('heading',{name:'Chushin / Zhongxin wall',exact:true})).toBeVisible();
  await expect(dojo.getByRole('article')).toHaveCount(2);
  await expect(dojo.getByRole('article',{name:'Shared event 401',exact:true})).toHaveCount(1);
  await expect(page.getByRole('combobox',{name:'Wall class',exact:true})).toHaveCount(0);
  expect(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth)).toBe(true);
 }
 await page.screenshot({path:testInfo.outputPath('shared-dojo-wall.png'),fullPage:true});
});

test('dojo directory keeps both schedule cards but renders their common wall only once',async({page})=>{
 await page.goto(`${NAV_ORIGIN}/community-feed?shared-dojo&directory`);
 await expect(page.getByRole('heading',{name:'Chushin',exact:true})).toBeVisible();
 await expect(page.getByRole('heading',{name:'Zhongxin',exact:true})).toBeVisible();
 await expect(page.getByRole('link',{name:'Aikido',exact:true})).toHaveAttribute('href',/dojo=.*101&class=.*201/);
 await expect(page.getByRole('link',{name:'Taijiquan',exact:true})).toHaveAttribute('href',/dojo=.*103&class=.*203/);
 await expect(page.getByRole('region',{name:'Dojo wall',exact:true})).toHaveCount(1);
 await expect(page.getByRole('heading',{name:'Chushin / Zhongxin wall',exact:true})).toBeVisible();
 await expect(page.getByRole('article',{name:'Shared event 401',exact:true})).toHaveCount(1);
 await page.getByRole('searchbox',{name:'Search dojos'}).fill('Zhongxin');
 await expect(page.getByRole('heading',{name:'Chushin',exact:true})).toHaveCount(0);
 await expect(page.getByRole('heading',{name:'Chushin / Zhongxin wall',exact:true})).toBeVisible();
});

test('Home drops newly historical content after refresh while dojo history remains available',async({page})=>{
 await page.goto(`${NAV_ORIGIN}/community-feed`);
 const home=page.getByRole('region',{name:'Home Feed',exact:true}),post=home.getByRole('article',{name:'Shared event 401',exact:true});
 await expect(post).toBeVisible();
 await page.evaluate(()=>{window.__memberWallFixture.posts[0].historical=true;});
 await post.getByRole('button',{name:'Like · 0',exact:true}).click();await expect(post).toHaveCount(0);
 await expect(page.getByRole('region',{name:'Dojo wall',exact:true}).getByRole('article')).toHaveCount(1);
});
