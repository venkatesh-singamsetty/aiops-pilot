# 🔐 Credentials & Secrets Setup Guide (Step-by-Step)

All secrets for **AIOpsPilot** live in a single gitignored `.env` file locally (copied from [`.env.example`](../.env.example)) and are pushed to **GitHub Actions Secrets** in one command via `./scripts/setup-github-envs.sh`. **Never commit `.env` to Git.**

```bash
cp .env.example .env
# Follow the steps below to fill in Section 2 of .env, then run:
./scripts/setup-github-envs.sh
```

---

## 1. `GH_PAT` — GitHub Personal Access Token
Used by **Jenkins GitHub Organization Scan** to automatically discover repositories tagged with topic `aiopspilot` (and by GitHub Actions where needed).

- **URL**: https://github.com/settings/tokens
- **Steps**:
  1. Click **Generate new token → Generate new token (classic)**.
  2. Name it `aiopspilot-jenkins-scan` and set an expiration (e.g. `90 days`).
  3. Select scopes:
     - `repo` (full control of private/public repositories)
     - `read:org` (read org membership & repos)
  4. Click **Generate token** and copy the `ghp_...` value into `.env`:
     ```bash
     GH_PAT="ghp_<your-token>"
     ```
- *Tip*: If you leave `GH_PAT=""` in `.env`, `./scripts/setup-github-envs.sh` automatically falls back to your authenticated `gh auth token`.

---

## 2. `OPENAI_API_KEY` — OpenAI API Key *(Optional)*
Powers the **AI Ops Portal** LangGraph ReAct agent (`gpt-4o-mini` + 16 read-only MCP tools). The live health dashboard, log viewer, and metrics work without it.

- **URL**: https://platform.openai.com/api-keys
- **Steps**:
  1. Sign in to the OpenAI Platform and open **API keys**.
  2. Click **Create new secret key**, name it `aiopspilot-portal`, and choose your project.
  3. Copy the `sk-proj-...` key into `.env`:
     ```bash
     OPENAI_API_KEY="sk-proj-<your-key>"
     ```
  4. *(Recommended)* Set a low monthly spend limit (e.g. \$5) at https://platform.openai.com/settings/organization/limits.

---

## 3. `BACKUP_PASSPHRASE` — AES-256 Jenkins Backup Encryption Key
Encrypts Jenkins build-history archives (`openssl enc -aes-256-cbc -pbkdf2 -salt`) before storing locally or uploading to AWS S3. Must be **at least 12 characters**.

- **Generate a strong 24-character passphrase locally**:
  ```bash
  openssl rand -base64 24 | tr -dc 'A-Za-z0-9' | head -c 24; echo
  ```
- Paste the generated value into `.env`:
  ```bash
  BACKUP_PASSPHRASE="<your-24-char-passphrase>"
  ```
- **Important**: Save a copy in your password manager — you need the exact same passphrase to decrypt and restore S3 backups.

---

## 4. `SLACK_WEBHOOK_URL` — Slack Incoming Webhook *(Optional)*
Routes Prometheus Alertmanager SRE alerts (`PrometheusRule` alerts in `kubernetes/observability/prometheus/alerts.yaml`) directly into your Slack `#alerts` channel.

- **URL**: https://api.slack.com/apps
- **Steps**:
  1. Click **Create New App → From scratch**.
  2. Name it `AIOpsPilot Alerts` and select your Slack workspace.
  3. In the left sidebar, open **Incoming Webhooks** and toggle **Activate Incoming Webhooks → On**.
  4. Click **Add New Webhook to Workspace**, choose your `#alerts` channel, and click **Allow**.
  5. Copy the Webhook URL (`https://hooks.slack.com/services/T.../B.../...`) into `.env`:
     ```bash
     SLACK_WEBHOOK_URL="https://hooks.slack.com/services/TXXXXXXXX/BXXXXXXXX/<your-token>"
     ```

---

## 5. Platform Admin Login, Read-Only Demo Viewer & Budget Alert Email
Set a strong private admin password for your admin user (`PLATFORM_ADMIN_USER`) plus an optional **read-only demo viewer** account (`DEMO_USER` / `DEMO_PASSWORD`) that is safe to share publicly (e.g., LinkedIn / portfolio demos):

```bash
# Section 1 (GitHub Variables)
PLATFORM_ADMIN_USER="your-username"
ADMIN_EMAIL="you@example.com"
DEMO_USER="demo"

# Section 2 (GitHub Secrets)
BUDGET_ALERT_EMAIL="you@example.com"
JENKINS_ADMIN_PASSWORD="<strong-jenkins-password>"
GRAFANA_ADMIN_PASSWORD="<strong-grafana-password>"
ARGOCD_ADMIN_PASSWORD="<strong-argocd-password>"
DEMO_PASSWORD="welcome123"   # Optional: creates read-only Viewer in Grafana + role:readonly in Argo CD
```

- **Admin (`PLATFORM_ADMIN_USER`)**: Full admin access in Jenkins, Argo CD (`role:admin`), and Grafana (`Admin`). Keep this password private and strong (20+ chars).
- **Read-Only Demo (`DEMO_USER`)**:
  - **Argo CD**: `role:readonly` (view apps, sync status, manifests — cannot sync/delete/edit)
  - **Grafana**: `Viewer` role (view dashboards, Loki logs, Tempo traces — cannot edit/delete)
  - **Jenkins**: `allowAnonymousRead: true` (view pipelines, stages, logs without login — cannot trigger builds, edit jobs, or access Script Console)
- *(If any admin password is left blank, the deploy scripts fall back to auto-generated random passwords. Leave `DEMO_PASSWORD=""` to disable the demo viewer account.)*

---

## 6. Sync Everything to GitHub Actions & Verify
```bash
./scripts/setup-github-envs.sh
gh variable list
gh secret list
```
Verify in your browser at: `https://github.com/<GITHUB_OWNER>/<GITHUB_REPO>/settings/secrets/actions`
