import assert from 'node:assert/strict';
import test from 'node:test';
import { loadRoute } from './load-route-test.mjs';

test('training sessions terminate on the server before any client or data access', () => {
  const unavailable = new Error('NEXT_HTTP_ERROR_FALLBACK;404');
  const page = loadRoute('app/admin/training-sessions/page.tsx', {
    'next/navigation': { notFound() { throw unavailable; } },
  }).default;
  assert.throws(() => page(), error => error === unavailable);
});

const { getNavigationForRole } = loadRoute('lib/navigation.ts', {});
for (const role of ['member', 'admin', 'super_admin']) {
  test(`${role} retains schedules and enrollment without a training-session link`, () => {
    const paths = Array.from(getNavigationForRole(role, { repositoryUpload: true, assessmentHistory: true }), item => item.href);
    assert.equal(paths.includes('/admin/training-sessions'), false);
    for (const path of ['/profile', '/dojos', '/schedules', '/calendar']) assert.ok(paths.includes(path), path);
    if (role !== 'member') {
      for (const path of ['/admin/members', '/admin/enrollment-requests']) assert.ok(paths.includes(path), path);
    }
  });
}
