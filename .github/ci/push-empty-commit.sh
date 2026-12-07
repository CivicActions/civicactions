#!/usr/bin/env bash
# Pushes an empty, GitHub-signed commit to a PR branch, so Pantheon's GitHub
# app builds the PR's multidev and the review-env checks run when it's done.
# Commits made through the GraphQL API are signed by GitHub, which the "Require
# Signed Commits" ruleset needs. Use the CI app's token: pushes made with
# GITHUB_TOKEN don't trigger PR workflows.
#
# Usage: push-empty-commit.sh <branch> <expected-head-sha> <reason>
# Env: GH_TOKEN (contents: write), REPO.
# Prints "pushed <sha>", or "moved <sha>" when the branch no longer points at
# the expected head (a newer push already triggers a build).
set -euo pipefail

BRANCH="$1"
EXPECTED_HEAD="$2"
REASON="$3"

HEAD_SHA=$(gh api "repos/${REPO}/branches/${BRANCH}" -q .commit.sha)
if [[ "${HEAD_SHA}" != "${EXPECTED_HEAD}" ]]; then
  echo "${BRANCH} moved to ${HEAD_SHA:0:7}; its push triggers a new build, so no empty commit is needed." >&2
  echo "moved ${HEAD_SHA}"
  exit 0
fi

NEW_SHA=$(jq -n \
  --arg repo "${REPO}" --arg branch "${BRANCH}" --arg head "${EXPECTED_HEAD}" \
  --arg body "${REASON}" \
  '{
    query: "mutation($input: CreateCommitOnBranchInput!) { createCommitOnBranch(input: $input) { commit { oid } } }",
    variables: { input: {
      branch: { repositoryNameWithOwner: $repo, branchName: $branch },
      expectedHeadOid: $head,
      message: { headline: "chore: recreate review environment", body: $body },
      fileChanges: {}
    } }
  }' | gh api graphql --input - -q '.data.createCommitOnBranch.commit.oid')

if [[ -z "${NEW_SHA}" ]]; then
  echo "::error::Could not push an empty commit to ${BRANCH}." >&2
  exit 1
fi
echo "Pushed empty commit ${NEW_SHA:0:7} to ${BRANCH}." >&2
echo "pushed ${NEW_SHA}"
