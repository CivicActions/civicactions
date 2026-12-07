# ADR-0002: CI/CD Pipeline, Automated PR Testing, and Gated Live Deployment

- Status: Accepted
- Date: 2026-10-27
- Decision owners: CivicActions Homesite Team

## Context

The CivicActions homesite rebuild is hosted on Pantheon using their external repository integration with GitHub as the source of truth. Pantheon maintains three standing environments (`dev`, `test`, `live`) and builds multidev review environments (`pr-N`) for each pull request.

To maintain code quality, verify visual and functional parity across responsive viewports, and streamline security patching, we require:
1. Automated quality and health checks on all PRs against their disposable review environments.
2. Safe automatic merging of low-risk, verified Dependabot security updates.
3. Gated deployment to `test` and `live` that promotes code safely without per-environment git branches (trunk-based delivery).
4. Prevention of live configuration overwrites and secret leaks.

## Decision

1. **Trunk-Based Workflow without Environment Branches**:
   - `master` is the sole long-lived branch and tracks Pantheon's `dev` environment.
   - Code is promoted to `test` and `live` via Pantheon environment deployments (`terminus env:deploy`), not through gitflow branches.
2. **Review Environment Test Trigger**:
   - The Pantheon GitHub App creates/syncs review environments and posts a PR comment (`Successfully created multidev environment...`).
   - GitHub Actions triggers environment testing from this comment event, verifies Pantheon finished deploying the PR head, using the GitHub deployment and status the Pantheon app records for each build (`PANTHEON_DEPLOYMENT_IDENTIFIER` is unreliable on newly created multidevs), runs `drush deploy`, health diagnostics, Playwright functional/accessibility suites, and visual regression against `dev`.
   - Review-env checks for PRs from external authors don't run automatically; a maintainer comments `/rerun-review-env` to run them.
   - PR comment commands, from anyone with write access (`review-env-commands.yml`): `/rerun-review-env` and `/refresh-content` re-run the checks through a `workflow_dispatch` of `pr-review-env.yml`, without a push; `/refresh-content` first copies `dev`'s database and files to the environment. `/approve-visual` accepts visual differences (see 3).
   - A `/recreate-review-env` PR comment from anyone with write access deletes the multidev and pushes an empty signed commit, so Pantheon rebuilds it from scratch. The same rebuild runs automatically when Pantheon comments "Failed to create multidev environment", up to three times since the last successful build or manual `/recreate-review-env`. Pantheon's GitHub app only creates environments in response to pushes, so a push is the trigger. Pushing to a broken environment without deleting it doesn't repair it: Pantheon reports the code sync as successful, but the site still serves "404 - Unknown Site".
   - Rebuild requests are idempotent: a queued request first waits for any running build, then does nothing if the environment came up after it was requested. This stops a queued request from tearing down an environment that an earlier retry has just built, which happened on two PRs on 2026-12-04. Rebuilds of different PRs run in parallel; each PR's run one at a time.
   - Pantheon multidev creates are unreliable. In the failure history (169 builds, September–December 2026), creates failed 34% of the time with nothing else happening and 70% of the time within 10 minutes after a multidev delete anywhere on the site, while updates to healthy environments failed 2% of the time. Other running creates and deletes during a create made no measurable difference, and there was no sign of a quota. So a rebuild waits until Pantheon has gone 10 minutes without a multidev delete before pushing, but doesn't wait for other creates. Dependabot closing a superseded PR (a delete) as it opens its replacement (a create) hits this routinely.
3. **No Reference Images in Version Control**:
   - Visual regression captures `dev` baselines dynamically in the same job before comparing against the review environment across desktop (1440px) and mobile (390px) viewports.
   - Visual results are reported in their own `ci/visual` status, which `ci/gate` requires, so differences block merging (and dependency auto-merge) on every PR until they are resolved or approved.
   - `/approve-visual [reason]` from anyone with write access, including the PR's author, accepts the current differences, for example after a theme change. Only results for the current head can be approved. The approval is recorded in a marker in a CI app comment, keyed to the head commit's git tree, so it carries over to commits that change no files (`/recreate-review-env`, content refreshes) and resets with the next code change. Approval works while content is stale, so reviewers can approve without overwriting content entered on the environment.
   - Screenshots that couldn't be compared (dev unavailable, errors) make `ci/visual` an error rather than a difference; `/rerun-review-env` retries.
   - Each difference in the PR comment links to a side-by-side image (dev reference, review environment, highlighted changes) uploaded as an unzipped workflow artifact, kept for 14 days.
   - Because `dev` is the reference, review-environment content must not predate `dev`'s last database replacement. Bot PR environments re-clone content from `dev` automatically in that case; developer PRs get a warning and a `ci/visual` description suggesting `/refresh-content`, since reviewers may have entered content on the review environment.
4. **Dependabot Classification & Auto-Merge**:
   - Dependabot updates are classified by diffing lockfiles across all packages.
   - Only patch/minor updates resolving known advisories (with Drupal core strictly patch-only) and touching only manifest/lock files receive `deps:security-verified` and auto-merge.
5. **Gated Automated Live Deployment**:
   - Automatic promotion to `live` occurs only if:
     - All pending commits between `live` and `master` are verified security updates.
     - `dev` matches `master`.
     - `live` has zero configuration drift and zero pending database updates.
     - The current time is within the Monday–Thursday 09:00–15:00 PT window and not a US federal holiday.
     - A manual release track record of at least 5 successful deployments has been achieved.
     - The `AUTO_DEPLOY_ENABLED` repository kill switch is active.
6. **No Automated Live Config Export (Secret Protection)**:
   - Live configuration drift is strictly verified before deployments (`config:status`), surfacing only config names and states—never values or YAML diffs.
   - Automated export of live config into git/PRs is avoided to prevent leaking production secrets in public repositories. Resolving live drift is a manual developer task.
7. **Terminus Session Caching for CI**:
   - Workflows delegate Terminus setup and authentication to `pantheon-systems/terminus-github-actions`, passing the machine token directly to the action.
   - The action encrypts and restores `$HOME/.terminus/cache/session` using GitHub Actions cache (`actions/cache`), preserving active sessions across workflow jobs and avoiding Auth0 authentication rate limits.
8. **Pantheon Edge Bypass for Browser Tests**:
   - The site is on Pantheon's Cloudflare-based Global CDN, which serves a bot challenge to headless browsers on `*.pantheonsite.io`. Playwright sends Pantheon's bot bypass token as `x-pantheon-bot-bypass`, only to `*.pantheonsite.io` hosts, never to third parties.
   - Sandbox-plan sites also show a "Sandbox Environment Notice" interstitial. Tests pre-set the `Deterrence-Bypass=1` cookie that its Continue button sets.
   - Each Playwright job fetches the current token from Pantheon's API at runtime (`.github/ci/pantheon-bot-bypass.mjs`) and exports it masked as `PANTHEON_BOT_BYPASS_TOKEN`, so there's no stored secret to rotate. In the review-environment job, this runs from a master checkout before any PR code, so PR code never sees the Pantheon machine token.

## Consequences

- **Positive**:
  - Consistent, automated gate on all PRs before merge.
  - Accelerated security patch delivery for tested minor/patch updates.
  - Zero risk of overwriting active live configuration or exposing secrets.
  - Reliable visual comparison that accounts for dynamic Drupal content.
- **Negative / Trade-offs**:
  - Developers must resolve live configuration drift manually if content editors make unexported config changes on production.
  - If feature commits land on `master` ahead of `live`, automated security deployment pauses until a human performs a manual release.

## Alternatives considered

- **Gitflow / Environment Branches (`dev`, `test`, `live` branches)**: Rejected. Introduces merge overhead, branch divergence, and cherry-picking friction.
- **Pantheon "Push to Pantheon" Action**: Rejected. Requires a Pantheon-hosted Git repository and Build Tools, incompatible with Pantheon's external repository integration architecture on this site.
- **Committed Visual Baselines (BackstopJS / Static PNGs)**: Rejected. Flaky on dynamic CMS sites with changing editorial content.
- **Automated Daily Config Drift PR**: Evaluated and explicitly rejected. Risk of committing credentials or API keys added on production into a public repository.

## References

- [Pantheon External Repositories Guide](https://docs.pantheon.io/guides/external-repositories)
- [Pantheon Terminus Scripting & CI Authentication](https://docs.pantheon.io/terminus/scripting#authenticate-terminus-for-continuous-integration)
- [Spec: PR Testing, Dependency Auto-Merge, and Gated Live Deployment](../../specs/002-pr-ci-auto-deploy/spec.md)
- [Plan: Architecture & Contracts](../../specs/002-pr-ci-auto-deploy/plan.md)
