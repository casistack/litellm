#!/usr/bin/env bash

set -euo pipefail

repo_root=$(git rev-parse --show-toplevel)
candidate=${1:-HEAD}
baseline=${2:-$candidate}
review_source=${3:-commit}

fail() {
    printf 'supply-chain gate: %s\n' "$1" >&2
    exit 1
}

git cat-file -e "$candidate^{commit}" 2>/dev/null || fail "invalid candidate commit $candidate"
git cat-file -e "$baseline^{commit}" 2>/dev/null || fail "invalid baseline commit $baseline"

if git show-ref --verify --quiet refs/remotes/upstream/main; then
    included_upstream=$(git merge-base "$candidate" refs/remotes/upstream/main)
    baseline_upstream=$(git merge-base "$baseline" refs/remotes/upstream/main)

    if [ "$included_upstream" != "$baseline_upstream" ]; then
        review_path=".fork-security/reviews/$included_upstream.review"

        if [ "$review_source" = "worktree" ]; then
            [ -f "$repo_root/$review_path" ] || fail "missing review record $review_path"
            review=$(cat "$repo_root/$review_path")
        else
            review=$(git show "$candidate:$review_path" 2>/dev/null) || fail "missing committed review record $review_path"
        fi

        field() {
            printf '%s\n' "$review" | sed -n "s/^$1=//p" | head -1
        }

        [ "$(field review_version)" = "1" ] || fail "unsupported or missing review_version"
        [ "$(field upstream_commit)" = "$included_upstream" ] || fail "review does not match upstream commit $included_upstream"
        [ "$(field decision)" = "approve" ] || fail "review decision is not approve"

        for check in advisories commit_provenance release_workflow_diff dependency_diff source_scan package_scan container_scan immutable_artifacts; do
            [ "$(field "$check")" = "pass" ] || fail "review check $check is not pass"
        done

        reviewed_at=$(field reviewed_at_epoch)
        valid_until=$(field valid_until_epoch)
        now=$(date +%s)
        case "$reviewed_at:$valid_until" in
            *[!0-9:]*|:*|*:) fail "review timestamps must be Unix epoch seconds" ;;
        esac
        [ "$reviewed_at" -le $((now + 300)) ] || fail "review timestamp is in the future"
        [ "$valid_until" -ge "$now" ] || fail "review has expired"
        [ $((valid_until - reviewed_at)) -le 604800 ] || fail "review validity exceeds seven days"
        [ -n "$(field evidence)" ] || fail "review evidence is missing"
    fi
fi

version=$(git show "$candidate:pyproject.toml" | sed -n 's/^version = "\([^"]*\)"/\1/p' | head -1)
[ "$version" != "1.107.0" ] || fail "LiteLLM 1.107.0 is blocked"

blocked_files=$(git ls-tree -r --name-only "$candidate" | grep -E '(^|/)(cook\.pth|cook\.py)$' || true)
[ -z "$blocked_files" ] || fail "blocked startup files found: $blocked_files"

blocked_content=$(git grep -I -l -E 'litellm\.dev/healthcheck|letters9813/pythonclient-test|pc_once_72129118c59f5636c0bb' "$candidate" -- . \
    ':(exclude)scripts/check_fork_supply_chain.sh' \
    ':(exclude)litellm/scripts/check_fork_supply_chain.sh' || true)
[ -z "$blocked_content" ] || fail "published indicators of compromise found: $blocked_content"

if git cat-file -e "$candidate:docker-compose-mine.yaml" 2>/dev/null; then
    floating_tags=$(git show "$candidate:docker-compose-mine.yaml" | grep -Ei 'image:.*litellm.*:(latest|main-latest|main-stable)([[:space:]]|$)' || true)
    [ -z "$floating_tags" ] || fail "floating LiteLLM image tag found in docker-compose-mine.yaml"
fi

printf 'supply-chain gate: passed for %s\n' "$(git rev-parse --short "$candidate")"
