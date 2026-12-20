import { test, expect } from "./fixtures";
import { NAV_ORIGIN } from "../../scripts/browser-smoke-config.mjs";

const profile = NAV_ORIGIN + "/member-wall?tabs";

test("profile and wall tabs load once and preserve both drafts", async ({page}, info) => {
  await page.goto(profile);
  const wall = page.getByRole("tab", {name:"Wall"});
  const details = page.getByRole("tab", {name:"Profile"});
  await expect(details).toHaveAttribute("aria-selected", "true");
  await page.getByLabel("Profile draft").fill("Unsent change");
  expect(await page.evaluate(() => window.__memberWallFixture.reads)).toBe(0);
  await wall.click();
  await expect(page).toHaveURL(profile+"#wall");
  await expect(page.getByRole("tabpanel", {name:"Wall"})).toBeVisible();
  await expect(page.getByLabel("Profile draft")).toBeHidden();
  await page.getByRole("button", {name:"0 comments"}).click();
  await page.getByLabel("Add a comment").fill("Unsent comment");
  await page.goBack();
  await expect(page.getByLabel("Profile draft")).toHaveValue("Unsent change");
  await expect(page.getByLabel("Add a comment")).toBeHidden();
  await page.goForward();
  await expect(page.getByLabel("Add a comment")).toHaveValue("Unsent comment");
  expect(await page.evaluate(() => window.__memberWallFixture.reads)).toBe(1);
  expect(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth)).toBe(true);
  await page.getByRole("button", {name:"0 comments"}).click();
  await page.screenshot({path:info.outputPath("wall-tabs.png"),fullPage:true});
});

test("a visitor opening the wall directly has no editing controls", async ({page}) => {
  await page.goto(profile+"&visitor#wall");
  await expect(page.getByRole("article")).toHaveCount(1);
  await expect(page.getByRole("button", {name:"Customize my wall"})).toHaveCount(0);
  const wall = page.getByRole("tab", {name:"Wall"});
  const details = page.getByRole("tab", {name:"Profile"});
  await wall.press("ArrowRight");
  await expect(details).toBeFocused();
  await details.press("Enter");
  await expect(page.getByRole("heading", {name:"Classes and dojos"})).toBeVisible();
  await details.press("End");
  await expect(wall).toBeFocused();
  await wall.press("Space");
  await expect(wall).toHaveAttribute("aria-selected", "true");
});

test("unavailable walls retain profile access and disclose no posts", async ({page}) => {
  await page.goto(profile+"&hidden#wall");
  await expect(page.getByText("This wall is not available.")).toBeVisible();
  await expect(page.getByRole("article")).toHaveCount(0);
  await page.getByRole("tab",{name:"Profile"}).click();
  await expect(page.getByText("Classes and dojos")).toBeVisible();
});

for (const reason of ["disabled","missing"]) {
  test("no wall query when "+reason, async ({page}) => {
    await page.goto(profile+"&"+reason+"#wall");
    await expect(page.getByText("Classes and dojos")).toBeVisible();
    await expect(page.getByRole("tablist")).toHaveCount(0);
    expect(await page.evaluate(() => window.__memberWallFixture.reads)).toBe(0);
  });
}
