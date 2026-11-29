import AxeBuilder from '@axe-core/playwright';
import { test, expect } from './fixtures';
import { NAV_ORIGIN } from '../../scripts/browser-smoke-config.mjs';
import { installRequestGate, releaseRequestGate } from './request-gate';

for (const role of ['member', 'admin', 'super_admin']) {
  for (const enabled of [false, true]) {
    test(`${role} history link is ${enabled ? 'explicitly enabled' : 'hidden by default'} in desktop and mobile navigation`, async ({ page }) => {
      await page.goto(`${NAV_ORIGIN}/profile?role=${role}${enabled ? '&history=enabled' : ''}`);
      await expect(page.getByRole('heading', { name: 'Navigation component fixture' })).toBeVisible();
      await page.setViewportSize({ width: 1440, height: 1000 });
      await expect(page.getByRole('navigation', { name: 'Desktop primary' }).getByRole('link', { name: 'Assessment History', exact: true, includeHidden: true })).toHaveCount(enabled ? 1 : 0);
      await page.setViewportSize({ width: 390, height: 844 });
      await page.getByRole('button', { name: 'Menu', exact: true }).click();
      await expect(page.getByRole('navigation', { name: 'Mobile primary' }).getByRole('link', { name: 'Assessment History', exact: true, includeHidden: true })).toHaveCount(enabled ? 1 : 0);
    });
  }
}

test('shared shell skip link moves keyboard focus to content', async ({ page, browserName }, testInfo) => {
  await page.goto(`${NAV_ORIGIN}/profile`);
  await expect(page.getByRole('heading', { name: 'Navigation component fixture' })).toBeVisible();
  // macOS Safari's full-item keyboard shortcut is Option/Alt+Tab. Do not
  // assume that shortcut changes the Windows/Linux WebKit port's settings.
  // https://support.apple.com/guide/safari/keyboard-shortcuts-and-gestures-cpsh003/mac
  const nextItem = browserName === 'webkit' && process.platform === 'darwin' ? 'Alt+Tab' : 'Tab';
  await page.keyboard.press(nextItem);
  await expect(page.getByRole('link', { name: 'Skip to content' })).toBeFocused();
  await expect(page.getByRole('link', { name: 'Skip to content' })).toBeInViewport();
  const outline = await page.getByRole('link', { name: 'Skip to content' }).evaluate(el => getComputedStyle(el).outlineStyle);
  expect(outline).toBe('solid');
  await page.screenshot({ path: testInfo.outputPath('skip-link-focused.png') });
  await page.keyboard.press('Enter');
  await expect(page.locator('#main-content')).toBeFocused();
  await page.keyboard.press(nextItem);
  await expect(page.getByRole('button', { name: 'Content action' })).toBeFocused();
});

test('mobile modal contains focus, closes with Escape and restores focus', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 });
  await page.goto(`${NAV_ORIGIN}/profile`);
  const menu = page.getByRole('button', { name: 'Menu', exact: true });
  await menu.click();
  const dialog = page.getByRole('dialog', { name: 'Jingwuguan Seibukan', exact: true });
  await expect(dialog).toBeVisible();
  await expect(menu).toHaveAttribute('aria-expanded', 'true');
  await expect(dialog.getByRole('button', { name: 'Close', exact: true })).toBeFocused();
  await page.keyboard.press('Shift+Tab');
  await expect(dialog.getByRole('button', { name: 'Sign out', exact: true })).toBeFocused();
  await page.keyboard.press('Tab');
  await expect(dialog.getByRole('button', { name: 'Close', exact: true })).toBeFocused();
  for (let index = 0; index < 10; index++) {
    await page.keyboard.press('Tab');
    expect(await dialog.evaluate(el => el.contains(document.activeElement))).toBe(true);
  }
  await page.keyboard.press('Escape');
  await expect(dialog).not.toBeVisible();
  await expect(menu).toHaveAttribute('aria-expanded', 'false');
  await expect(menu).toBeFocused();
});

for (const role of ['member', 'admin', 'super_admin']) {
  test(`${role} mobile sign out stays visible on a short screen and reports failures`, async ({ page }) => {
    await installRequestGate(page, 'sign-out');
    await page.setViewportSize({ width: 390, height: 568 });
    await page.goto(`${NAV_ORIGIN}/profile?role=${role}`);
    await page.getByRole('button', { name: 'Menu', exact: true }).click();
    const dialog = page.getByRole('dialog');
    const signOut = dialog.getByRole('button', { name: 'Sign out', exact: true });
    await expect(signOut).toBeInViewport({ ratio: 1 });
    expect((await signOut.boundingBox())!.height).toBeGreaterThanOrEqual(44);
    await signOut.click();
    await expect(dialog.getByRole('button', { name: 'Signing out...', exact: true })).toBeDisabled();
    await releaseRequestGate(page, 'sign-out');
    await expect(dialog.getByRole('alert')).toHaveText('Unable to sign out. Please try again.');
    await expect(signOut).toBeEnabled();
    await expect(signOut).toBeInViewport({ ratio: 1 });
    await expect(page).toHaveURL(`${NAV_ORIGIN}/profile?role=${role}`);
    const scan = await new AxeBuilder({ page }).withTags(['wcag2a', 'wcag2aa', 'wcag21aa', 'wcag22aa']).analyze();
    expect(scan.violations).toEqual([]);
  });
}

test('desktop resize closes a mobile modal and releases background interaction', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 });
  await page.goto(`${NAV_ORIGIN}/profile`);
  await page.getByRole('button', { name: 'Menu', exact: true }).click();
  await expect(page.getByRole('dialog')).toBeVisible();
  await page.setViewportSize({ width: 1440, height: 1000 });
  await expect(page.getByRole('dialog')).not.toBeVisible();
  await page.getByRole('button', { name: 'Content action' }).click();
  // WebKit does not focus a button on pointer activation. Assert the actual
  // effect to prove the background is interactive, independently of focus.
  await expect(page.getByRole('status')).toHaveText('Content action activated');
  expect(await page.evaluate(() => getComputedStyle(document.body).overflow)).not.toBe('hidden');
});

for (const role of ['member', 'admin', 'super_admin']) {
  test(`${role} navigation presentation has scoped links, current-page state and no automated accessibility violations`, async ({ page }, testInfo) => {
    await page.goto(`${NAV_ORIGIN}/profile?role=${role}`);
    await expect(page.getByRole('heading', { name: 'Navigation component fixture' })).toBeVisible();
    if (page.viewportSize()!.width < 1024) await page.getByRole('button', { name: 'Menu', exact: true }).click();
    await expect(page.getByRole('link', { name: 'Profile', exact: true })).toHaveAttribute('aria-current', 'page');
    const primary = page.getByRole('navigation', { name: page.viewportSize()!.width < 1024 ? 'Mobile primary' : 'Desktop primary' });
    for (const name of ['Subscription', 'Payments', 'Subscriptions', 'Settlements']) {
      await expect(primary.getByRole('link', { name, exact: true, includeHidden: true })).toHaveCount(0);
    }
    await expect(primary.getByRole('button', { name: 'Finance', exact: true, includeHidden: true })).toHaveCount(0);
    await expect(primary.getByRole('link', { name: 'Reports', exact: true, includeHidden: true })).toHaveCount(role === 'member' ? 0 : 1);
    await expect(primary.getByRole('link', { name: 'Enrollment Requests', exact: true, includeHidden: true })).toHaveCount(role === 'member' ? 0 : 1);
    await expect(primary.getByRole('link', { name: 'Members', exact: true, includeHidden: true })).toHaveCount(role === 'member' ? 0 : 1);
    await expect(primary.getByRole('link', { name: 'Classes', exact: true, includeHidden: true })).toHaveCount(role === 'super_admin' ? 1 : 0);
    expect(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth)).toBe(true);
    const scan = await new AxeBuilder({ page }).withTags(['wcag2a', 'wcag2aa', 'wcag21aa', 'wcag22aa']).analyze();
    expect(scan.violations).toEqual([]);
    await page.screenshot({ path: testInfo.outputPath(`${role}-navigation.png`), fullPage: true });
  });
}

test('reduced-motion preference removes long transitions', async ({ page }) => {
  await page.emulateMedia({ reducedMotion: 'reduce' });
  await page.goto(`${NAV_ORIGIN}/profile`);
  await expect(page.getByRole('heading', { name: 'Navigation component fixture' })).toBeVisible();
  const durations = await page.locator('a').evaluateAll(elements => elements.map(el => parseFloat(getComputedStyle(el).transitionDuration)));
  expect(durations.every(duration => duration <= 0.001)).toBe(true);
});

test('account disclosure supports keyboard dismissal and shows sign-out failure without claiming success', async ({ page }) => {
  await installRequestGate(page, 'sign-out');
  await page.setViewportSize({ width: 1440, height: 1000 });
  await page.goto(`${NAV_ORIGIN}/profile`);
  const trigger = page.getByRole('button', { name: 'Account menu', exact: true });
  await trigger.click();
  const menu = page.getByRole('region', { name: 'Account menu', exact: true });
  await expect(menu).toBeVisible();
  await expect(menu.getByRole('button', { name: 'Sign out', exact: true })).toBeFocused();
  await page.keyboard.press('Escape');
  await expect(menu).not.toBeVisible();
  await expect(trigger).toBeFocused();
  await trigger.press('Enter');
  await menu.getByRole('button', { name: 'Sign out', exact: true }).click();
  await expect(menu.getByRole('button', { name: 'Signing out...', exact: true })).toBeDisabled();
  await releaseRequestGate(page, 'sign-out');
  await expect(menu.getByRole('alert')).toHaveText('Unable to sign out. Please try again.');
  await expect(menu.getByRole('button', { name: 'Sign out', exact: true })).toBeEnabled();
  await expect(page).toHaveURL(`${NAV_ORIGIN}/profile`);
  const scan = await new AxeBuilder({ page }).withTags(['wcag2a', 'wcag2aa', 'wcag21aa', 'wcag22aa']).analyze();
  expect(scan.violations).toEqual([]);
});

test('compact groups expand one at a time and keep the current route visible', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 568 });
  await page.goto(NAV_ORIGIN + '/profile?role=super_admin');
  await page.getByRole('button', { name: 'Menu', exact: true }).click();
  const nav = page.getByRole('navigation', { name: 'Mobile primary' });
  await expect(nav.getByRole('link')).toHaveCount(2);
  await nav.getByRole('button', { name: 'Members', exact: true }).click();
  await expect(nav.getByRole('link', { name: 'Account Claims' })).toBeVisible();
  await nav.getByRole('button', { name: 'Training', exact: true }).click();
  await expect(nav.getByRole('link', { name: 'Account Claims' })).toBeHidden();
  await expect(nav.getByRole('link', { name: 'Calendar' })).toBeVisible();
  await expect(page.getByRole('button', { name: 'Sign out', exact: true })).toBeInViewport();
});
