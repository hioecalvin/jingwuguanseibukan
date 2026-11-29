import { test, expect } from './fixtures';
// The signed-out layout must still protect these retired URLs. Direct page
// notFound behavior is separately exercised by finance-disabled-ui.test.mjs.
for (const path of ['/subscription', '/admin/payments', '/admin/subscriptions', '/admin/settlements']) {
  test('retired financial URL retains login protection: ' + path, async ({ page, backend }) => {
    await page.goto(path);
    await expect(page).toHaveURL(/\/login(?:\?|$)/);
    await expect(page.getByRole('button', { name: 'Log In', exact: true })).toBeVisible();
    expect(backend.calls.filter(call => /payment|subscription|settlement/.test(call.path))).toEqual([]);
  });
}
