import AxeBuilder from '@axe-core/playwright';

import { NAV_ORIGIN } from '../../scripts/browser-smoke-config.mjs';
import { test, expect } from './fixtures';

type LastTrainingFixtureState = {
  failNextTraining: boolean;
  trainingCalls: Array<{ name: string; args: Record<string, unknown> }>;
};

function fixtureState(page: import('@playwright/test').Page) {
  return page.evaluate(() =>
    (window as Window & { __lastTrainingFixture: LastTrainingFixtureState }).__lastTrainingFixture,
  );
}

test('Admin sees preserved training history without recording controls', async ({ page }) => {
  await page.goto(NAV_ORIGIN + '/admin-last-training');
  await expect(page.getByRole('heading', { name: 'Member Management' })).toBeVisible();
  await page.getByRole('button', { name: 'Member ID 0101: Fixture Member', exact: true }).click();
  const member = page.getByRole('article').filter({ has: page.getByRole('heading', { name: 'Fixture Member' }) });
  await expect(member.locator('.member-overview').getByText('Last Training Session', { exact: true })).toBeVisible();
  await expect(member).toContainText('01/08/2026');
  await expect(page.getByRole('button', { name: 'Update Training Session', exact: true })).toHaveCount(0);
  await expect(member.getByRole('button', { name: /Mark.*trained today|Save Date Correction/i })).toHaveCount(0);
  await expect(member.getByLabel('Correct or backdate the session')).toHaveCount(0);
  expect((await fixtureState(page)).trainingCalls).toEqual([]);
  expect(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth)).toBe(true);
  const scan = await new AxeBuilder({ page }).withTags(['wcag2a', 'wcag2aa', 'wcag21aa', 'wcag22aa']).analyze();
  expect(scan.violations).toEqual([]);
});

test('Member sees server-calculated recency and the safe unavailable fallback', async ({ page }) => {
  await page.goto(`${NAV_ORIGIN}/profile-contact`);
  const aikido = page.getByRole('article').filter({ hasText: 'Fixture Aikido Dojo' });
  const karate = page.getByRole('article').filter({ hasText: 'Fixture Karate Dojo' });
  await expect(aikido).toContainText('Last Training Session');
  await expect(aikido).toContainText('12 days ago');
  await expect(karate).toContainText('Last Training Session');
  await expect(karate).toContainText('01/08/2026');
  await expect.poll(async () => (await page.evaluate(() =>
    (window as Window & { __profileContactFixture: { trainingRequests: number } }).__profileContactFixture.trainingRequests,
  ))).toBe(1);

  await page.goto(`${NAV_ORIGIN}/profile-contact?training-error=1`);
  await expect(page.getByText('Your profile loaded, but the latest training-session status is temporarily unavailable.')).toBeVisible();
  await expect(page.getByRole('article').filter({ hasText: 'Fixture Aikido Dojo' })).toContainText('Temporarily unavailable');
  await expect(page.getByRole('article').filter({ hasText: 'Fixture Karate Dojo' })).toContainText('Temporarily unavailable');
});
