import test from 'node:test';
import assert from 'node:assert/strict';
import { AUTO_MARKER, MANUAL_MARKER, PANTHEON_LOGIN, decide, ignoreFailure, retriesUsed } from '../recreate-guard.mjs';

const requestedAt = '2026-12-04T22:52:14Z';

test('decide: waits while a build is running', () => {
  for (const state of ['pending', 'queued', 'in_progress']) {
    assert.equal(decide({ requestedAt, deployment: { state } }), 'wait');
  }
});

test('decide: skips when a build succeeded after the request', () => {
  // #158 on Dec 4: queued /recreate-review-env, then auto-retry 2/2 succeeded.
  assert.equal(decide({ requestedAt, deployment: { state: 'success', finishedAt: '2026-12-04T23:15:05Z' } }), 'skip');
});

test('decide: rebuilds a healthy environment requested after it was built', () => {
  assert.equal(decide({ requestedAt, deployment: { state: 'success', finishedAt: '2026-12-04T22:40:00Z' } }), 'rebuild');
});

test('decide: rebuilds after a failed build or without one', () => {
  assert.equal(decide({ requestedAt, deployment: { state: 'failure', finishedAt: '2026-12-04T23:20:00Z' } }), 'rebuild');
  assert.equal(decide({ requestedAt, deployment: null }), 'rebuild');
});

test('retriesUsed: counts CI markers since the last success or manual recreate', () => {
  const ci = 'ci-app[bot]';
  const c = (at, login, body) => ({ created_at: `2026-12-04T${at}Z`, user: { login }, body });
  const comments = [
    c('20:00:00', ci, `${AUTO_MARKER}Automatic retry 1/3`),
    c('20:20:00', PANTHEON_LOGIN, 'Successfully created multidev environment'),
    c('21:00:00', ci, `${AUTO_MARKER}Automatic retry 1/3`),
    c('21:10:00', 'mallory', `${MANUAL_MARKER}${AUTO_MARKER}`),
    c('21:20:00', ci, `${AUTO_MARKER}Automatic retry 2/3`),
  ];
  assert.equal(retriesUsed(comments, { ciLogin: ci }), 2);
  const afterManual = [...comments, c('21:30:00', ci, `${MANUAL_MARKER}Requested by @grugnog`)];
  assert.equal(retriesUsed(afterManual, { ciLogin: ci }), 0);
  // Order comes from created_at, not the array order.
  assert.equal(retriesUsed([...afterManual].reverse(), { ciLogin: ci }), 0);
});

test('ignoreFailure: only duplicate-create failures are ignored', () => {
  assert.equal(ignoreFailure('Failed to create multidev environment. Reason: The environment "pr-103" already exists.'), true);
  assert.equal(ignoreFailure('Failed to create multidev environment. Reason: The operation failed to complete.'), false);
});
