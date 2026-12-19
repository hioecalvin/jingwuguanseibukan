import {test,expect} from "./fixtures";
import {NAV_ORIGIN} from "../../scripts/browser-smoke-config.mjs";

test("personal wall keeps historical dates, detects changes and protects drafts", async ({page},info)=>{
 await page.goto(NAV_ORIGIN+"/member-wall");
 const wall=page.getByRole("region",{name:"Member wall",exact:true});
 await expect(wall.getByText(/Posted [56] min ago/)).toBeVisible();
 await expect(wall.locator('time[datetime="2020-06-07"]')).toBeVisible();
 await wall.getByRole("button",{name:"0 comments"}).click();
 const input=wall.getByLabel("Add a comment",{exact:true});
 await input.fill("Keep my draft");
 await wall.getByRole("button",{name:"Refresh",exact:true}).scrollIntoViewIfNeeded();
 await page.evaluate(()=>{
   window.__memberWallFixture.posts[0].title="Updated seminar";
   document.dispatchEvent(new Event("visibilitychange"));
 });
 const update=wall.getByRole("button",{name:"Show updates"});
 await expect(update).toBeVisible();
 await expect(input).toHaveValue("Keep my draft");
 page.once("dialog",d=>d.dismiss());
 await update.click();
 await expect(input).toHaveValue("Keep my draft");
 await input.fill("");
 await update.click();
 await expect(wall.getByRole("article",{name:"Updated seminar"})).toBeVisible();
 await expect(update).toHaveCount(0);
 expect(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth)).toBe(true);
 await expect(wall.locator("time").first()).toHaveAttribute("title",/WIB$/);
 await page.screenshot({path:info.outputPath("personal-wall.png"),fullPage:true});
});

test("member wall recovers from a missed check and clears a withdrawn wall",async({page})=>{
 await page.goto(NAV_ORIGIN+"/member-wall");
 const wall=page.getByRole("region",{name:"Member wall",exact:true});
 await wall.getByRole("button",{name:"Refresh",exact:true}).scrollIntoViewIfNeeded();
 await page.evaluate(()=>{
   window.__memberWallFixture.fail=true;
   document.dispatchEvent(new Event("visibilitychange"));
 });
 await expect(wall.getByText("Couldn’t check for updates")).toBeVisible();
 await page.evaluate(()=>{
   window.__memberWallFixture.fail=false;
   window.__memberWallFixture.hidden=true;
   document.dispatchEvent(new Event("visibilitychange"));
 });
 await expect(wall.getByText("This wall is not available.")).toBeVisible();
 await expect(wall.getByRole("article")).toHaveCount(0);
});
