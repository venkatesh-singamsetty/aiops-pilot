# AIOpsPilot Pre-Baked Jenkins LTS Image (cuts pod startup from ~3 min to ~25s)
# Built multi-arch (arm64 + amd64) by .github/workflows/build-jenkins.yml -> GHCR
FROM jenkins/jenkins:2.580.3-jdk21

COPY --chown=jenkins:jenkins plugins.txt /usr/share/jenkins/ref/plugins.txt
RUN jenkins-plugin-cli --plugin-file /usr/share/jenkins/ref/plugins.txt
