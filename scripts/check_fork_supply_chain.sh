#!/usr/bin/env bash

set -euo pipefail

repo_root=$(git rev-parse --show-toplevel)
candidate=${1:-HEAD}
approval_file="$repo_root/.fork-security/approved-upstream-commit"

fail() {
    printf 'supply-chain gate: %s\n' "$1" >&2
    exit 1
}

git cat-file -e "$candidate^{commit}" 2>/dev/null || fail "invalid candidate commit $candidate"
[ -f "$approval_file" ] || fail "missing $approval_file"

approved=$(tr -d '[:space:]' < "$approval_file")
git cat-file -e "$approved^{commit}" 2>/dev/null || fail "approved upstream commit is unavailable locally"

if git show-ref --verify --quiet refs/remotes/upstream/main; then
    included_upstream=$(git merge-base "$candidate" refs/remotes/upstream/main)
    git merge-base --is-ancestor "$included_upstream" "$approved" || fail "upstream commit $included_upstream has not been approved"
fi

version=$(git show "$candidate:pyproject.toml" | sed -n 's/^version = "\([^"]*\)"/\1/p' | head -1)
[ "$version" != "1.107.0" ] || fail "LiteLLM 1.107.0 is blocked"

blocked_files=$(git ls-tree -r --name-only "$candidate" | grep -E '(^|/)(cook\.pth|cook\.py)$' || true)
[ -z "$blocked_files" ] || fail "blocked startup files found: $blocked_files"

blocked_content=$(git grep -I -l -E 'litellm\.dev/healthcheck|letters9813/pythonclient-test|pc_once_72129118c59f5636c0bb' "$candidate" -- . \
    ':(exclude)scripts/check_fork_supply_chain.sh' || true)
[ -z "$blocked_content" ] || fail "published indicators of compromise found: $blocked_content"

if git cat-file -e "$candidate:docker-compose-mine.yaml" 2>/dev/null; then
    floating_tags=$(git show "$candidate:docker-compose-mine.yaml" | grep -Ei 'image:.*litellm.*:(latest|main-latest|main-stable)([[:space:]]|$)' || true)
    [ -z "$floating_tags" ] || fail "floating LiteLLM image tag found in docker-compose-mine.yaml"
fi

printf 'supply-chain gate: passed for %s with approved upstream %s\n' "$(git rev-parse --short "$candidate")" "$(git rev-parse --short "$approved")"
