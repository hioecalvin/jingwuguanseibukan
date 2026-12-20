import { test, expect } from "./fixtures";
import { NAV_ORIGIN } from "../../scripts/browser-smoke-config.mjs";

test("anniversary opt-in is separate from birthday and can be withdrawn", async ({page}) => {
  await page.goto(NAV_ORIGIN + "/wall-preferences?anniversary");
  const box = page.getByLabel("Celebrate my JS anniversary");
  const save = page.getByRole("button", { name: "Save anniversary preference" });
  await expect(box).not.toBeChecked();
  await box.check();
  await save.click();
  await expect(page.getByText("Anniversary preference saved.")).toBeVisible();
  await expect(page.getByLabel("Allow my birthday celebration")).not.toBeChecked();
  await box.uncheck();
  await save.click();
  await expect(save).toBeDisabled();
  await expect(page.getByText("Anniversary preference saved.")).toBeVisible();
  expect(await page.evaluate(() => window.__wallPreferenceFixture.calls.filter(c => c.name.startsWith("save_")).map(c=>c.args))).toEqual([
    {enable_anniversary:true,expected_version:0},{enable_anniversary:false,expected_version:1}
  ]);
  expect(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth)).toBe(true);
});

test("ineligible anniversaries stay off and allow withdrawal", async ({page}) => {
  const box=page.getByLabel("Celebrate my JS anniversary");
  for(const reason of ["minor","missing"]){
    await page.goto(NAV_ORIGIN+"/wall-preferences?anniversary&"+reason);
    await expect(box).toBeDisabled();
    await expect(box).not.toBeChecked();
  }
  await page.goto(NAV_ORIGIN+"/wall-preferences?anniversary&missing&wasEnabled");
  await box.uncheck();
  await page.getByRole("button",{name:"Save anniversary preference"}).click();
  await expect(page.getByText("Anniversary preference saved.")).toBeVisible();
  await expect(box).not.toBeChecked();
});

test("uncertain anniversary saves require reloading the server choice",async({page})=>{
  await page.goto(NAV_ORIGIN+"/wall-preferences?anniversary");
  const box=page.getByLabel("Celebrate my JS anniversary");
  await box.check();
  await page.evaluate(()=>{window.__wallPreferenceFixture.loseResponse=true;});
  await page.getByRole("button",{name:"Save anniversary preference"}).click();
  await page.getByRole("button",{name:"Reload anniversary preference"}).click();
  await expect(box).toBeChecked();
  await expect(page.getByRole("button",{name:"Save anniversary preference"})).toBeDisabled();
});
