#!/usr/bin/env bash
# Prepares a rebuild of a PR's Pantheon review environment. Requests are
# idempotent ("make pr-N healthy"), so a request is skipped if the environment
# was built successfully after it was made, and a running build is never torn
# down. Otherwise deletes the multidev and waits until Pantheon has had no
# multidev deletes for a while; push-empty-commit.sh then triggers the build.
#
# Usage: recreate-review-env.sh <pr-number> <requested-at (ISO time)>
# Env: GH_TOKEN (read access), REPO, PANTHEON_SITE; Terminus must be
# authenticated. Optional: BUILD_WAIT (s, default 3600), HEAD_WAIT (600),
# QUIET (600), QUIET_TIMEOUT (1800).
# Prints "skip <sha> <state> <time>" or "push <head-sha> <branch>" last.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=SCRIPTDIR/pantheon.sh
source "${SCRIPT_DIR}/pantheon.sh"

PR_NUMBER="$1"
REQUESTED_AT="$2"
ENV_NAME="pr-${PR_NUMBER}"
BUILD_WAIT="${BUILD_WAIT:-3600}"
HEAD_WAIT="${HEAD_WAIT:-600}"
QUIET="${QUIET:-600}"
QUIET_TIMEOUT="${QUIET_TIMEOUT:-1800}"

pr_head() {
  gh api "repos/${REPO}/pulls/${PR_NUMBER}" -q '"\(.state) \(.head.sha) \(.head.ref) \(.head.repo.full_name)"'
}

env_exists() {
  grep -qx "${ENV_NAME}" <<< "$(terminus multidev:list "${SITE}" --format=list 2>/dev/null)"
}

# 1. Wait for Pantheon to finish building the environment, then decide. Builds
# can take over 40 minutes, so a slow build is waited for, not replaced. A head
# that has no build yet (a push Pantheon hasn't picked up) gets HEAD_WAIT.
START=$(date +%s)
while true; do
  read -r STATE HEAD_SHA HEAD_REF HEAD_REPO <<< "$(pr_head)"
  if [[ "${STATE}" != "open" ]]; then
    echo "::error::PR #${PR_NUMBER} is ${STATE}." >&2
    exit 1
  fi
  if [[ "${HEAD_REPO}" != "${REPO}" ]]; then
    echo "::error::PR #${PR_NUMBER} comes from a fork (${HEAD_REPO}); its branch can't be updated." >&2
    exit 1
  fi
  DEP_SHA="" DEP_STATE="none" DEP_AT=""
  read -r DEP_SHA DEP_STATE DEP_AT <<< "$(deployment_info "${ENV_NAME}")" || true
  DECISION=$(node "${SCRIPT_DIR}/recreate-guard.mjs" decide \
    --requested-at "${REQUESTED_AT}" --state "${DEP_STATE:-none}" --finished-at "${DEP_AT:-}")
  ELAPSED=$(( $(date +%s) - START ))
  if [[ "${DECISION}" == "rebuild" && "${DEP_SHA}" != "${HEAD_SHA}" ]] && (( ELAPSED < HEAD_WAIT )); then
    DECISION="wait"
  fi
  # Pantheon reports code syncs onto a broken environment as successful.
  if [[ "${DECISION}" == "skip" ]] && env_unknown_site "${ENV_NAME}"; then
    echo "${ENV_NAME} was reported built, but Pantheon serves \"404 - Unknown Site\" for it." >&2
    DECISION="rebuild"
  fi
  echo "${ENV_NAME}: latest build ${DEP_SHA:0:7} ${DEP_STATE:-none} ${DEP_AT}; head ${HEAD_SHA:0:7}; requested ${REQUESTED_AT}: ${DECISION}" >&2
  [[ "${DECISION}" != "wait" ]] && break
  if (( ELAPSED > BUILD_WAIT )); then
    echo "Pantheon is still building ${ENV_NAME} after ${BUILD_WAIT}s; rebuilding anyway." >&2
    break
  fi
  sleep 30
done

if [[ "${DECISION}" == "skip" ]]; then
  echo "${ENV_NAME} was built successfully at ${DEP_AT}, after the request; nothing to do." >&2
  echo "skip ${DEP_SHA} ${DEP_STATE} ${DEP_AT}"
  exit 0
fi

# 2. Delete the environment. Pushing to a broken one only syncs code onto it:
# Pantheon reports success, but the site stays "404 - Unknown Site".
if env_exists; then
  echo "Deleting ${SITE}.${ENV_NAME}..." >&2
  terminus multidev:delete "${SITE}.${ENV_NAME}" --yes >&2
  for _ in $(seq 1 24); do
    env_exists || break
    sleep 5
  done
  if env_exists; then
    echo "::error::${ENV_NAME} still exists after deletion." >&2
    exit 1
  fi
else
  echo "No ${ENV_NAME} multidev exists; Pantheon will create it on the next push." >&2
fi

# 3. Creates that start within about 10 minutes after a multidev delete fail
# far more often, and Pantheon's edge cleanup is queued after the delete
# returns. Push anyway after QUIET_TIMEOUT: a failure gets an automatic retry.
sleep 30
wait_multidev_quiet "${QUIET_TIMEOUT}" "${QUIET}" >&2 || true

echo "push ${HEAD_SHA} ${HEAD_REF}"
