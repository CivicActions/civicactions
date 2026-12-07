// Decisions for rebuilding a PR's review environment (review-env-commands.yml,
// recreate-review-env.sh). Requests are idempotent: "make pr-N healthy", so a
// queued request is skipped if the environment came up after it was made.
//
// CLI:
//   node recreate-guard.mjs decide --requested-at <iso> --state <state> [--finished-at <iso>]
//     prints "wait", "skip" or "rebuild"
//   gh api --paginate --slurp repos/<repo>/issues/<pr>/comments \
//     | node recreate-guard.mjs retries-used --ci <login>
//     prints the number of automatic retries since the last reset
//   node recreate-guard.mjs ignore-failure < pantheon-comment.txt
//     exits 0 when the Pantheon failure needs no rebuild
import fs from 'node:fs';
import { parseArgs } from 'node:util';
import { pathToFileURL } from 'node:url';

export const PANTHEON_LOGIN = 'pantheon-site-integration[bot]';
export const AUTO_MARKER = '<!-- ci:auto-recreate -->';
export const MANUAL_MARKER = '<!-- ci:manual-recreate -->';

const RUNNING = new Set(['pending', 'queued', 'in_progress']);

/**
 * @param requestedAt When the rebuild was requested (ISO time).
 * @param deployment Latest Pantheon deployment of the environment:
 *   { state, finishedAt } or null when there is none.
 * @returns "wait" while a build is running, "skip" when a build succeeded
 *   after the request, otherwise "rebuild".
 */
export function decide({ requestedAt, deployment }) {
  if (!deployment) return 'rebuild';
  if (RUNNING.has(deployment.state)) return 'wait';
  if (deployment.state === 'success' && deployment.finishedAt && Date.parse(deployment.finishedAt) > Date.parse(requestedAt)) {
    return 'skip';
  }
  return 'rebuild';
}

/**
 * Counts automatic retries since the budget was last reset by a successful
 * build (Pantheon's "Successfully created" comment) or a manual
 * /recreate-review-env. Only the CI app's own markers count.
 */
export function retriesUsed(comments, { ciLogin }) {
  let used = 0;
  for (const comment of [...comments].sort((a, b) => Date.parse(a.created_at) - Date.parse(b.created_at))) {
    const login = comment.user?.login;
    const body = comment.body || '';
    if (login === PANTHEON_LOGIN && body.startsWith('Successfully created')) used = 0;
    if (login !== ciLogin) continue;
    if (body.includes(MANUAL_MARKER)) used = 0;
    if (body.includes(AUTO_MARKER)) used++;
  }
  return used;
}

/**
 * Pantheon failures that don't need a rebuild: "already exists" comes from a
 * duplicate create request while the environment is being built.
 */
export function ignoreFailure(body) {
  return /already exists/i.test(body || '');
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const [command, ...rest] = process.argv.slice(2);
  const { values } = parseArgs({
    args: rest,
    options: {
      'requested-at': { type: 'string' },
      state: { type: 'string' },
      'finished-at': { type: 'string' },
      ci: { type: 'string' },
    },
  });
  if (command === 'decide') {
    const deployment = values.state && values.state !== 'none'
      ? { state: values.state, finishedAt: values['finished-at'] }
      : null;
    console.log(decide({ requestedAt: values['requested-at'], deployment }));
  } else if (command === 'retries-used') {
    // `gh api --paginate --slurp` gives an array of pages.
    const comments = JSON.parse(fs.readFileSync(0, 'utf8')).flat();
    console.log(retriesUsed(comments, { ciLogin: values.ci }));
  } else if (command === 'ignore-failure') {
    process.exit(ignoreFailure(fs.readFileSync(0, 'utf8')) ? 0 : 1);
  } else {
    console.error('Usage: recreate-guard.mjs decide|retries-used|ignore-failure ...');
    process.exit(2);
  }
}
