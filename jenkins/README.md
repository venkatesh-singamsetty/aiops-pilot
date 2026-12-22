# Pre-Baked Jenkins LTS Image (`ghcr.io/<owner>/aiops-pilot-jenkins`)

Pre-bakes the 12 pinned Jenkins plugins (and ~90 transitive dependencies) into `jenkins/jenkins:2.580.3-jdk21` at image build time, cutting Jenkins pod startup from **~3 minutes down to ~25 seconds**.

## Files
- `VERSION` — Immutable image tag (`<jenkins-lts>-r<rev>`, e.g. `2.580.3-jdk21-r1`). Bump `-rN` on plugin updates or the base tag on LTS upgrades so `prod` is never overwritten.
- `Dockerfile` — Based on `jenkins/jenkins:2.580.3-jdk21`; runs `jenkins-plugin-cli` during image build.
- `plugins.txt` — Exact 20 pinned DevOps plugins verified against Jenkins LTS `2.580.3-jdk21`.

## Automated Multi-Arch Build & Upgrade Flow
1. Update `Dockerfile` or `plugins.txt`, bump `VERSION` (e.g. `2.580.3-jdk21-r2`), and push to `develop` or `main`.
2. [`.github/workflows/build-jenkins.yml`](../.github/workflows/build-jenkins.yml) automatically builds & pushes multi-arch (`arm64` + `amd64`) to `ghcr.io/<GITHUB_OWNER>/aiops-pilot-jenkins:<VERSION>`.
3. Bump `controller.image.tag` in `kubernetes/jenkins/controllers/controller-main/values-{local,dev,prod}.yaml` — Argo CD detects the new tag and rolls out in ~60 seconds.
