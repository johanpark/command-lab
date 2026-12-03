#!/usr/bin/env bash
source /opt/cmdlab/lib/helpers.sh
source /usr/local/lib/lab-docker.sh
set -e
wait_docker
ensure_busybox
build_fake_jenkins 2.492.3 jenkins/jenkins:2.492.3-lts jenkins/jenkins:lts

# 취약한 플러그인 3개: 최신 버전이 지금 Jenkins 와 안 맞는 것 하나 + 나머지 둘
first=$(rand_pick git workflow-cps docker-workflow)
vuln="$first $(printf '%s\n' git credentials script-security workflow-cps docker-workflow | grep -vx "$first" | shuf -n 2 | tr '\n' ' ')"
secret_set vuln "$vuln"
plugins="matrix-auth:3.2.2 $JENKINS_BASE_PLUGINS"
adv=""
while IFS='|' read -r n last fixed id title; do
  [ -n "$n" ] || continue
  if grep -qw -- "$n" <<< "$vuln"; then
    plugins="$plugins $n:$last"
    echo "$n $fixed" >> /opt/cmdlab/secret/fixed
    adv="$adv$(printf '%-14s %-16s %-14s %-13s %s' "$id" "$n" "<= $last" "$fixed" "$title")"$'\n'
  else
    plugins="$plugins $n:$fixed"
  fi
done <<< "$JENKINS_WARNINGS"
jobs=$(printf '%s\n' deploy-api build-frontend nightly-backup release-mobile integration-test sonar-scan | shuf -n 3 | tr '\n' ' ')
secret_set jobs "$jobs"
seed_jenkins_home jenkins_home jenkins/jenkins:2.492.3-lts "$jobs" "$plugins"
for p in $plugins; do echo "${p%%:*} ${p#*:}"; done > /opt/cmdlab/secret/before
docker run -d --name jenkins -p 8080:8080 -p 50000:50000 -v jenkins_home:/var/jenkins_home \
  --restart unless-stopped -e TZ=Asia/Seoul jenkins/jenkins:2.492.3-lts >/dev/null
wait_jenkins

{
  echo "Jenkins Security Advisory - Plugins  (command-lab 실습용 가상 권고문)"
  echo "======================================================================"
  echo "아래 플러그인에 취약점이 있습니다. FIXED(고쳐진 버전) 이상으로 업데이트하세요."
  echo
  printf '%-14s %-16s %-14s %-13s %s\n' ID PLUGIN AFFECTED FIXED DESCRIPTION
  printf '%s' "$adv"
} > "$H/plugin-advisory.txt"
give "$H/plugin-advisory.txt"
