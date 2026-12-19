#!/usr/bin/env bash
# vercel-ignore.sh — Vercel's Ignored Build Step for the spec-driven workflow. vercel.json calls it:
#
#   "ignoreCommand": "bash <path to the repository root>.sdd/bin/vercel-ignore.sh [<glob>...]; [ $? -ne 1 ]"
#
# Vercel runs the command in its Root Directory, so the path is relative to it (`../` for a project
# whose Root Directory is `frontend`, nothing for the repository root). Vercel's convention: exit 1 =
# build, exit 0 = skip. The trailing `[ $? -ne 1 ]` turns anything but this script's own "build" (a
# missing file, a crash) into a skip: the step fails closed.
#
# Why a script: Vercel caps `ignoreCommand` at 256 characters (openapi.vercel.sh/vercel.json,
# `maxLength: 256`) and refuses a longer one, which fails every deployment, production included.
#
# - A preview build (VERCEL_ENV=preview) never reaches production: it builds, unguarded. It is tested
#   first, before any download: the token below is usually set for Production only, so without it the
#   guard could not be downloaded and every preview would be skipped.
# - A production build is judged by the deploy guard of the last production deployment
#   (VERCEL_GIT_PREVIOUS_SHA), never by the pushed commit's: deploy-guard.sh is downloaded at that commit
#   with DEPLOY_GUARD_TOKEN (read-only: Contents, Pull requests, Actions, Metadata), after deepening
#   Vercel's shallow clone, and only when that deployment is on the pushed commit's first-parent line.
#   The globs are passed on to it (`deploy-guard.sh --vercel [<glob>...]`): it builds only when it says
#   deploy and a matching path changed since that deployment. Anything else skips: no previous
#   production deployment, a previous one without the guard (the adoption, until the owner's first
#   redeploy without the Ignored Build Step), a failed download, a guard that refuses or cannot judge.
#
# This file is read from the PUSHED commit, like vercel.json, so it is gate machinery (`.sdd/**`): a pull
# request that changes it is merged by the owner. Copied verbatim by sdd-init and replaced by
# `--refresh`; tests: .sdd/bin/test_merge_conditions.py (VercelIgnoreScriptTest).
set -u

if [ "${VERCEL_ENV:-}" = "preview" ]; then
  echo "vercel-ignore: preview build, not guarded (it never reaches production): build"
  exit 1
fi

previous=${VERCEL_GIT_PREVIOUS_SHA:-}
commit=${VERCEL_GIT_COMMIT_SHA:-}
token=${DEPLOY_GUARD_TOKEN:-}
slug="${VERCEL_GIT_REPO_OWNER:-}/${VERCEL_GIT_REPO_SLUG:-}"
if [ -z "$previous" ] || [ -z "$commit" ] || [ "$slug" = "/" ]; then
  echo "vercel-ignore: no previous production deployment to judge against (or Vercel's system environment variables are not exposed): skip"
  exit 0
fi

# Vercel clones 10 commits: deepen the clone so the last production deployment can be found on the pushed
# commit's first-parent line (a failure leaves it shallow, and the check below skips).
git -c http.extraHeader="Authorization: Basic $(printf 'x-access-token:%s' "$token" | base64 | tr -d '\n')" \
  fetch -q --unshallow "${GITHUB_SERVER_URL:-https://github.com}/$slug.git" "$commit" 2>/dev/null
if ! git rev-list --first-parent "$commit" 2>/dev/null | grep -qx "$previous"; then
  echo "vercel-ignore: the last production deployment ${previous:0:7} is not on the first-parent line of ${commit:0:7} (or the clone could not be deepened): skip"
  exit 0
fi

guard=$(mktemp "${TMPDIR:-/tmp}/sdd-vercel-guard.XXXXXX") || { echo "vercel-ignore: no temporary file: skip"; exit 0; }
trap 'rm -f "$guard"' EXIT
if ! curl -fsSL -H "Authorization: Bearer $token" -H 'Accept: application/vnd.github.raw' -o "$guard" \
    "${GITHUB_API_URL:-https://api.github.com}/repos/$slug/contents/.sdd/bin/deploy-guard.sh?ref=$previous"; then
  echo "vercel-ignore: the deploy guard of ${previous:0:7} could not be downloaded (no guard there yet, or DEPLOY_GUARD_TOKEN missing or refused): skip"
  exit 0
fi

# The guard: exit 1 = build, anything else = skip.
bash "$guard" --vercel ${1+"$@"}
if [ $? -eq 1 ]; then
  exit 1
fi
exit 0
