#!/usr/bin/env bash
source /opt/cmdlab/lib/helpers.sh
source /usr/local/lib/lab-docker.sh
set -e
wait_docker
ensure_busybox
# 인터넷이 없으니 docker pull 대신 미리 받아 둔 것처럼 이미지를 만들어 둔다
build_fake_jenkins 2.479.3 jenkins/jenkins:2.479.3-lts
build_fake_jenkins 2.492.3 jenkins/jenkins:2.492.3-lts jenkins/jenkins:lts
build_fake_jenkins 2.505 jenkins/jenkins:2.505 jenkins/jenkins:latest

jobs=$(printf '%s\n' deploy-api build-frontend nightly-backup release-mobile integration-test sonar-scan infra-terraform db-migration | shuf -n 4 | tr '\n' ' ')
secret_set jobs "$jobs"
seed_jenkins_home jenkins_home jenkins/jenkins:2.479.3-lts "$jobs" \
  "git:5.2.2 credentials:1337.2 script-security:1369.3 workflow-cps:3.9 matrix-auth:3.2.3 docker-workflow:580.2 $JENKINS_BASE_PLUGINS"
opts="-Xmx$(rand_pick 512m 768m 1g) -Duser.timezone=Asia/Seoul"
secret_set opts "$opts"
docker run -d --name jenkins -p 8080:8080 -p 50000:50000 -v jenkins_home:/var/jenkins_home \
  --restart unless-stopped -e JAVA_OPTS="$opts" -e TZ=Asia/Seoul jenkins/jenkins:2.479.3-lts >/dev/null
wait_jenkins

cat > "$H/security-advisory.txt" <<'TXT'
Jenkins Security Advisory  (command-lab 실습용 가상 권고문)
==========================================================

SECURITY-9001 / 심각도: Critical
  내장 CLI 를 통해 인증 없이 서버의 임의 파일을 읽을 수 있음

  영향받는 버전
    - Jenkins weekly 2.499 이하
    - Jenkins LTS    2.492.2 이하

  고쳐진 버전
    - Jenkins weekly 2.500
    - Jenkins LTS    2.492.3

  권장 조치
    LTS 를 쓰는 서버는 Jenkins LTS 2.492.3 으로 업그레이드하세요.
TXT
give "$H/security-advisory.txt"
