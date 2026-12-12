import { test, expect } from './fixtures';
import { NAV_ORIGIN } from '../../scripts/browser-smoke-config.mjs';

test('training session page is unavailable without loading the recording form', async ({ page }) => {
  await page.goto(NAV_ORIGIN + '/training-sessions');
  await expect(page.getByRole('heading', { name: 'Page not found' })).toBeVisible();
  await expect(page.getByRole('button', { name: /Submit session|Save changes|Edit session/ })).toHaveCount(0);
  await expect(page.getByLabel('Class and host dojo')).toHaveCount(0);
});
