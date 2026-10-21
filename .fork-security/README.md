# Upstream security approval

Every merge that introduces a newer `upstream/main` commit requires its own review record. Copy `review.template` to `reviews/<full-upstream-sha>.review`, complete the review, set a validity window of no more than seven days, and commit the record before merging upstream

Each check must be based on current evidence rather than a permanent allowlist or blocklist. Review authoritative advisories and incident notices, verify the upstream commit and release provenance, inspect changes to release workflows and dependencies, scan source and packaged contents without executing them, scan the built container, and record immutable artifact digests. Set `decision=approve` only when every check passes. Put concise references, commands, report paths, checksums, and digests in `evidence`

The merge and push hooks reject missing, stale, incomplete, mismatched, or expired review records. Published indicators of compromise remain supplemental tripwires and are not treated as proof that an otherwise unknown release is safe

Run `make install-hooks` once in each clone or worktree. Git hooks are local and GitHub web merges bypass them, so merge upstream through a clone with the hooks installed
