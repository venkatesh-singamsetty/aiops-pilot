# Skill: GitHub Repository Governance & Settings Baseline

- **Purpose**: Capture and reproducibly apply/restore every non-default GitHub repository setting, branch protection rule, environment policy, Actions permission, and GHCR package visibility used in AIOpsPilot (reusable across future repositories).
- **When to Use**: When bootstrapping a new repository, auditing drift, or restoring GitHub settings if they are accidentally changed or corrupted.

## 1. Non-Default Repository Settings Baseline

| Setting Area | Key | Baseline Value | Why (vs GitHub Default) |
| :--- | :--- | :--- | :--- |
| **Merge Commits** | `allow_merge_commit` / `merge_commit_title` / `merge_commit_message` | `true` / `PR_TITLE` / `PR_BODY` | Clean release commit messages using PR title & description instead of default branch merge text |
| **Squash Merging** | `allow_squash_merge` / `squash_merge_commit_title` / `squash_merge_commit_message` | `true` / `PR_TITLE` / `PR_BODY` | Keeps squashed PR commits clean with PR title + summary body |
| **Rebase Merging** | `allow_rebase_merge` | `true` | Allows linear history when desired |
| **Auto-Delete Branches** | `delete_branch_on_merge` | `true` | Automatically cleans up merged feature/Dependabot branches *(re-create long-lived `develop` if deleted on merge)* |
| **Actions Default Token** | `default_workflow_permissions` | `read` | Least-privilege `GITHUB_TOKEN`; workflows explicitly opt in to `id-token: write`, `contents: write`, `packages: write` |
| **Branch Protection (`main`)** | `required_pull_request_reviews.required_approving_review_count` | `0` *(solo repo)* / `1+` *(team)* | Enforces PR workflow + CI gates without self-approval deadlock on solo-maintained repos |
| **Branch Protection (`main`)** | `required_status_checks` | `strict: true` + all 4 CI jobs | Blocks merging stale or failing PRs into `main` |
| **Branch Protection (`main`)** | `required_conversation_resolution` | `true` | Ensures all review threads are resolved before merge |
| **Branch Protection (`main`)** | `allow_force_pushes` / `allow_deletions` | `false` / `false` | Protects immutable `main` release history |
| **Branch Protection (`develop`)** | `allow_deletions` / `allow_force_pushes` | `false` / `false` (no PR gate) | Prevents `delete_branch_on_merge` from auto-deleting long-lived `develop` while still auto-cleaning `feature/*` & `dependabot/*` branches |
| **Environments** | `dev` / `prod` | `dev`: any branch; `prod`: `main` only | Prevents unreviewed feature branches from deploying to `prod` |
| **GHCR Packages** | Container package visibility | `public` (`aiops-pilot-portal`, `aiops-pilot-jenkins`) | Allows EKS / Kind nodes to pull images without managing `imagePullSecret` |
| **AWS OIDC Trust** | `token.actions.githubusercontent.com:sub` | Both `repo:<owner>/<repo>:*` and `repo:<owner>@<owner_id>/<repo>@<repo_id>:*` | Supports both classic and GitHub's immutable numeric-ID OIDC subject format |

## 2. One-Command Restore / Apply (`gh api`)

Run against any repository (`REPO="owner/repo"`) to apply or repair the exact baseline:

```bash
REPO="$(gh repo view --json nameWithOwner -q .nameWithOwner)"

# 1. Pull Request merge & branch cleanup settings
gh api -X PATCH "repos/${REPO}" -H "Accept: application/vnd.github+json" --input - <<'EOF'
{
  "allow_merge_commit": true,
  "merge_commit_title": "PR_TITLE",
  "merge_commit_message": "PR_BODY",
  "allow_squash_merge": true,
  "squash_merge_commit_title": "PR_TITLE",
  "squash_merge_commit_message": "PR_BODY",
  "allow_rebase_merge": true,
  "delete_branch_on_merge": true
}
EOF

# 2. Least-privilege Actions workflow token permissions
gh api -X PUT "repos/${REPO}/actions/permissions/workflow" \
  -f default_workflow_permissions=read -F can_approve_pull_request_reviews=false

# 3. Environments, main branch protection (0 approving reviews + 4 CI checks), Vars & Secrets
./scripts/setup-github-envs.sh
```

## 3. Quick Drift Audit Command

```bash
REPO="$(gh repo view --json nameWithOwner -q .nameWithOwner)"
gh api "repos/${REPO}" --jq '{default_branch, merge_commit_title, merge_commit_message, squash_merge_commit_title, squash_merge_commit_message, delete_branch_on_merge}'
gh api "repos/${REPO}/branches/main/protection" --jq '{strict: .required_status_checks.strict, checks: .required_status_checks.contexts, reviews: .required_pull_request_reviews.required_approving_review_count, force_push: .allow_force_pushes.enabled}'
gh api "repos/${REPO}/environments" --jq '.environments[] | {name, deployment_branch_policy}'
```
