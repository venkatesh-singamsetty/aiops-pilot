# Skill: Dependabot PR Consolidation (`dependabot-consolidation`)

Use when starting a new working branch or consolidating open Dependabot PRs into `develop` so all weekly dependency updates (`pip`, `docker`, `terraform`, `github-actions`) are validated and merged in **one single PR** without burning duplicate CI runs.

## 1. Mandatory Security & Ownership Gates

1. **Bot-Only Author Filter**:
   - **ONLY** consolidate PRs where `author.login == "app/dependabot"` and `author.is_bot == true`:
     ```bash
     gh pr list --author "app/dependabot" --state open --json number,title,headRefName,author
     ```
   - **NEVER** auto-consolidate or close PRs authored by human contributors.
2. **Collaborator Verification**:
   - Verify the authenticated GitHub user has `admin`, `maintain`, or `write` permission on the repo before closing any superseded Dependabot PR.
3. **Push-Before-Close Rule**:
   - **NEVER** close a Dependabot PR until its commits are merged, validated locally + in CI, and confirmed pushed to `origin/<working-branch>`.

## 2. Step-by-Step Consolidation Workflow

1. Sync `develop` with `main`:
   ```bash
   git checkout develop && git pull origin main
   ```
2. Fetch and merge each open `app/dependabot` branch into `develop`:
   ```bash
   git fetch origin
   git merge --no-edit origin/<dependabot-branch-1> origin/<dependabot-branch-2> ...
   ```
3. Run full local validation (`./scripts/validate-local.sh` + `python3 -m py_compile portal/app/*.py`).
4. Push `develop`, open **1 consolidated PR** to `main`, wait for all 4 required CI checks (plus Portal multi-arch GHCR build if `portal/` changed), and merge to `main`.
5. Close each superseded Dependabot PR with a comment linking to the merged consolidated PR (GitHub automatically deletes the remote Dependabot branches), then run `git fetch --prune`.
