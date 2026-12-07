#!/usr/bin/env bash
# Pantheon CLI helper library for CivicActions homesite CI/CD
set -euo pipefail

SITE="${PANTHEON_SITE:-civicactions}"

env_url() {
  local env="$1"
  echo "https://${env}-${SITE}.pantheonsite.io"
}

# Succeeds when Pantheon serves its own "404 - Unknown Site" page for an
# environment. A failed create can leave a multidev that is listed, and even
# reports later code syncs as successful deployments, with no site behind it.
env_unknown_site() {
  grep -qi '<title>404 - Unknown site' <<< "$(curl -s -m 30 "$(env_url "$1")/")"
}

# Fetch the deployed git commit SHA for dev, test, or live from code-log
env_sha() {
  local env="$1"
  terminus env:code-log "${SITE}.${env}" --format=json 2>/dev/null | python3 -c "
import sys, json
try:
    data = json.load(sys.stdin)
    if isinstance(data, dict):
        commits = list(data.values())
    elif isinstance(data, list):
        commits = data
    else:
        commits = []
    if commits:
        print(commits[0].get('hash', ''))
    else:
        print('')
except Exception:
    print('')
"
}

# Print "<sha> <state> <updated_at>" for the most recent GitHub deployment of
# an environment. Pantheon's GitHub app records a deployment for each build with
# the exact commit it deployed and an in_progress/success/failure status;
# updated_at is when its latest status was posted (when a finished build
# finished). The state is "pending" when no status has been posted yet; prints
# nothing if there is no deployment. Uses DEPLOYMENTS_TOKEN when set, otherwise
# GH_TOKEN.
deployment_info() {
  local env="$1"
  local repo="${REPO:-${GITHUB_REPOSITORY}}"
  local token="${DEPLOYMENTS_TOKEN:-${GH_TOKEN:-}}"
  local dep id sha status
  dep=$(GH_TOKEN="${token}" gh api "repos/${repo}/deployments?environment=${env}&per_page=1" \
    -q '.[0] | select(.) | "\(.id) \(.sha) \(.created_at)"') || return 1
  [[ -z "${dep}" ]] && return 0
  read -r id sha created <<< "${dep}"
  status=$(GH_TOKEN="${token}" gh api "repos/${repo}/deployments/${id}/statuses?per_page=1" \
    -q '.[0] | select(.) | "\(.state) \(.created_at)"') || return 1
  echo "${sha} ${status:-pending ${created}}"
}

# Print "<sha> <state>" for the most recent GitHub deployment of an environment
# (see deployment_info).
latest_deployment() {
  local info
  info=$(deployment_info "$1") || return 1
  [[ -n "${info}" ]] && echo "${info% *}"
  return 0
}

# Print the epoch time an environment's database was last replaced by a
# Pantheon "Clone database" workflow, or 0 if none is in the workflow history.
last_db_clone_at() {
  local env="$1"
  terminus workflow:list "${SITE}" --format=json 2>/dev/null | python3 -c '
import sys, json
env = sys.argv[1]
try:
    data = json.load(sys.stdin)
except Exception:
    print(0)
    sys.exit()
items = list(data.values()) if isinstance(data, dict) else data
times = [int(w.get("finished_at") or 0) for w in items
         if w.get("env") == env and w.get("status") == "succeeded"
         and (w.get("workflow") or "").startswith("Clone database")]
print(max(times, default=0))
' "${env}"
}

# Print how many managed files (file entities) have no file on disk in an
# environment. Pantheon's content copy can silently drop uploaded files.
missing_files() {
  local env="$1"
  local count
  # shellcheck disable=SC2016 # PHP code, not shell.
  count=$(drush "${env}" -- php:eval '$n = 0; foreach (\Drupal::entityTypeManager()->getStorage("file")->loadMultiple() as $f) { if (!file_exists($f->getFileUri())) { $n++; } } echo $n, PHP_EOL;' 2>/dev/null | tail -n 1)
  [[ "${count}" =~ ^[0-9]+$ ]] || return 1
  echo "${count}"
}

# Check if a short SHA matches the beginning of a full SHA
sha_matches() {
  local short="$1"
  local full="$2"
  if [[ -z "${short}" || -z "${full}" ]]; then
    return 1
  fi
  if [[ "${full}" == "${short}"* ]]; then
    return 0
  else
    return 1
  fi
}

# Wait for active Pantheon workflows for an environment to complete, then fail
# if the most recent one failed. Code syncs include the Integrated Composer
# build, which regularly takes 8-10+ minutes, so the default timeout is 30m.
wait_workflows() {
  local env="$1"
  local timeout="${2:-1800}"
  local start_time
  start_time=$(date +%s)

  echo "Waiting for active workflows on ${SITE}.${env} (timeout: ${timeout}s)..."
  while true; do
    local state running last_status last_name
    state=$(terminus workflow:list "${SITE}" --format=json 2>/dev/null | python3 -c "
import sys, json
env_target = '${env}'
try:
    data = json.load(sys.stdin)
    items = list(data.values()) if isinstance(data, dict) else (data if isinstance(data, list) else [])
    env_items = [w for w in items if w.get('env') == env_target]
    active = [w for w in env_items if w.get('status') in ('running', 'queued')]
    latest = max(env_items, key=lambda w: w.get('started_at') or 0) if env_items else {}
    print(len(active), latest.get('status', 'none'), latest.get('workflow', ''), sep='\t')
except Exception:
    print('0', 'unknown', '', sep='\t')
")
    IFS=$'\t' read -r running last_status last_name <<< "${state}"

    if [[ "${running}" -eq 0 ]]; then
      if [[ "${last_status}" == "failed" ]]; then
        echo "Latest Pantheon workflow on ${SITE}.${env} failed: ${last_name}" >&2
        return 1
      fi
      echo "No running workflows on ${SITE}.${env} (latest: ${last_name:-none}, ${last_status})."
      return 0
    fi

    local current_time
    current_time=$(date +%s)
    if (( current_time - start_time > timeout )); then
      echo "Timed out waiting for workflows on ${SITE}.${env} after ${timeout}s." >&2
      return 1
    fi

    sleep 10
  done
}

# Wait until no multidev delete, the "Clean up Advanced Edge configuration"
# that follows one, or content clone into dev is running, and the last delete
# or cleanup on the site finished at least quiet_seconds ago. Creates that start
# within about 10 minutes after any multidev delete fail far more often (70%,
# against 34% otherwise), while deletes during a running create and other
# running creates make no measurable difference, so creates are not waited for.
# Creates copy dev, so content clones into dev also count. These workflows run
# without an environment, so wait_workflows doesn't see them.
wait_multidev_quiet() {
  local timeout="${1:-1800}"
  local quiet="${2:-600}"
  local start_time busy
  start_time=$(date +%s)
  echo "Waiting for ${quiet}s without Pantheon multidev deletes on ${SITE} (timeout: ${timeout}s)..."
  while true; do
    busy=$(terminus workflow:list "${SITE}" --format=json 2>/dev/null | python3 -c '
import sys, json, re, time
quiet = int(sys.argv[1])
raw = sys.stdin.read()
# Skip anything Terminus prints before the JSON (PHP deprecation notices).
starts = [i for i in (raw.find("{"), raw.find("[")) if i >= 0]
try:
    data = json.loads(raw[min(starts):])
except Exception:
    print(-1)
    sys.exit()
items = list(data.values()) if isinstance(data, dict) else data
deletes = [w for w in items if not w.get("env")
           and re.search(r"^Delete a Multidev|Advanced Edge", w.get("workflow") or "")]
dev_clones = [w for w in items if w.get("env") == "dev"
              and (w.get("workflow") or "").startswith("Clone ")]
active = sum(1 for w in deletes + dev_clones if w.get("status") in ("running", "queued"))
finished = [w.get("finished_at") or 0 for w in deletes]
recent = 1 if finished and time.time() - max(finished) < quiet else 0
print(active + recent)
' "${quiet}")
    if [[ "${busy}" == "0" ]]; then
      echo "No Pantheon multidev deletes in the last ${quiet}s on ${SITE}."
      return 0
    fi
    [[ "${busy}" == "-1" ]] && echo "Could not read Pantheon's workflow list; retrying." >&2
    if (( $(date +%s) - start_time > timeout )); then
      echo "Timed out waiting for Pantheon multidev deletes on ${SITE} to settle after ${timeout}s." >&2
      return 1
    fi
    sleep 15
  done
}

# Run drush command with retries and suppressed SSH host key prompts
drush() {
  local env="$1"
  shift
  # Callers write `drush <env> -- <cmd>`; Terminus adds its own `--` separator,
  # and a second one would make remote Drush treat Terminus' appended -y as an argument.
  [[ "${1:-}" == "--" ]] && shift
  local max_attempts=3
  local attempt=1
  local exit_code=0

  while (( attempt <= max_attempts )); do
    if terminus drush "${SITE}.${env}" -- "$@"; then
      return 0
    else
      exit_code=$?
      echo "Drush command failed on ${SITE}.${env} (attempt ${attempt}/${max_attempts}): drush $*" >&2
      (( attempt++ ))
      sleep 5
    fi
  done

  return "${exit_code}"
}
