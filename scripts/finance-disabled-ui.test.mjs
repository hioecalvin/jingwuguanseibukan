import assert from 'node:assert/strict';
import test from 'node:test';
import { loadRoute } from './load-route-test.mjs';

const disabledRoutes = [
  'app/(member)/subscription/page.tsx',
  'app/admin/payments/page.tsx',
  'app/admin/subscriptions/page.tsx',
  'app/admin/settlements/page.tsx',
];
for (const route of disabledRoutes) {
  test(route + ' stops rendering before loading a client or finance data', () => {
    const unavailable = new Error('NEXT_HTTP_ERROR_FALLBACK;404');
    const page = loadRoute(route, { 'next/navigation': { notFound() { throw unavailable; } } }).default;
    assert.throws(() => page(), error => error === unavailable);
  });
}

const { getNavigationForRole } = loadRoute('lib/navigation.ts', {});
for (const role of ['member', 'admin', 'super_admin']) {
  test(role + ' has no financial navigation and retains profile and class workflows', () => {
    const items = getNavigationForRole(role, { repositoryUpload: true, assessmentHistory: true });
    const paths = Array.from(items, item => item.href);
    for (const path of ['/subscription', '/admin/payments', '/admin/subscriptions', '/admin/settlements']) {
      assert.equal(paths.includes(path), false, path);
    }
    for (const path of ['/profile', '/dojos', '/schedules', '/notifications']) assert.ok(paths.includes(path), path);
    if (role !== 'member') {
      for (const path of ['/admin/members', '/admin/enrollment-requests', '/admin/reports', '/admin/break-request']) assert.ok(paths.includes(path), path);
    }
  });
}

const { isFinancialNotification } = loadRoute('lib/financial-notifications.ts', {});
test('historical financial notifications are hidden without hiding enrollment or account activity', () => {
  for (const notification_type of ['monthly_subscription_charge', 'subscription_unpaid_reminder', 'membership_payment_confirmation_pending', 'membership_payment_confirmation_approved', 'membership_payment_confirmation_rejected', 'dojo_settlement_submitted']) {
    assert.equal(isFinancialNotification({ notification_type, reference_type: null }), true, notification_type);
  }
  for (const reference_type of ['membership_subscription_charge', 'membership_payment_confirmation', 'dojo_settlement']) {
    assert.equal(isFinancialNotification({ notification_type: 'legacy_notice', reference_type }), true, reference_type);
  }
  for (const notification_type of ['class_enrollment_requested', 'class_enrollment_approved', 'class_enrollment_rejected', 'member_claim', 'announcement_published', 'membership_break_requested']) {
    assert.equal(isFinancialNotification({ notification_type, reference_type: null }), false, notification_type);
  }
});
