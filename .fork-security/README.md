# Upstream security approval

Before merging a newer `upstream/main`, review current LiteLLM advisories and release provenance, inspect the proposed commit and artifacts without executing them, and scan for published indicators of compromise

After the review passes, replace the SHA in `approved-upstream-commit` with the exact reviewed upstream commit and commit that approval before running the merge. The merge and push hooks reject any newer upstream commit. An active incident, unclear provenance, missing evidence, or failed scan blocks approval

Run `make install-hooks` once in each clone or worktree. Git hooks are local and GitHub web merges bypass them, so merge upstream through a clone with the hooks installed
