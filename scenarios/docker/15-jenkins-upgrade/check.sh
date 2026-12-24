#!/usr/bin/env bash
source /opt/cmdlab/lib/helpers.sh
jobs=$(secret_get jobs); opts=$(secret_get opts)

bk=$(ls -t "$H"/backup/*.tar.gz "$H"/backup/*.tgz 2>/dev/null | head -n 1)
if [ -z "$bk" ]; then
  fail "~/backup 에 jenkins_home 백업(.tar.gz)이 있다"
else
  list=$(tar tzf "$bk" 2>/dev/null)
  ok=1
  grep -E '(^|/)config\.xml$' <<< "$list" | grep -qvE '(^|/)(jobs|users|nodes)/' || ok=0
  grep -qE '(^|/)secrets/master\.key$' <<< "$list" || ok=0
  for j in $jobs; do grep -qE "(^|/)jobs/$j/config\.xml$" <<< "$list" || ok=0; done
  [ "$ok" = 1 ] && pass "~/backup 에 jenkins_home 백업(.tar.gz)이 있다" \
    || fail "~/backup 에 jenkins_home 백업(.tar.gz)이 있다 ($(basename "$bk") 안에 config.xml, secrets/, jobs/*/config.xml 이 다 있어야 해요. tar tzf 로 확인)"
fi

img=$(docker inspect -f '{{.Config.Image}}' jenkins 2>/dev/null)
[ "$img" = jenkins/jenkins:2.492.3-lts ] && pass "jenkins 컨테이너가 jenkins/jenkins:2.492.3-lts 이미지다" \
  || fail "jenkins 컨테이너가 jenkins/jenkins:2.492.3-lts 이미지다 (지금: ${img:-컨테이너 없음}. lts·latest 처럼 움직이는 태그 말고 버전을 고정한 태그로)"

ver=""
for i in $(seq 1 20); do
  ver=$(curl -sI --max-time 2 http://127.0.0.1:8080/login 2>/dev/null | tr -d '\r' | sed -n 's/^X-Jenkins: //p')
  [ -n "$ver" ] && break; sleep 0.5
done
[ "$ver" = 2.492.3 ] && pass "8080 의 Jenkins 가 2.492.3 버전으로 응답한다" \
  || fail "8080 의 Jenkins 가 2.492.3 버전으로 응답한다 (지금: ${ver:-응답 없음}. curl -sI localhost:8080 | grep X-Jenkins)"

mnt=$(docker inspect -f '{{range .Mounts}}{{if eq .Destination "/var/jenkins_home"}}{{.Type}} {{.Name}}{{end}}{{end}}' jenkins 2>/dev/null)
[ "$mnt" = "volume jenkins_home" ] && pass "/var/jenkins_home 에 기존 jenkins_home 볼륨이 연결됐다" \
  || fail "/var/jenkins_home 에 기존 jenkins_home 볼륨이 연결됐다 (지금: ${mnt:-연결 없음})"

api=$(curl -s --max-time 3 http://127.0.0.1:8080/api/json 2>/dev/null)
miss=""
for j in $jobs; do jq -e --arg j "$j" '.jobs[] | select(.name == $j)' <<< "$api" >/dev/null 2>&1 || miss="$miss $j"; done
[ -z "$miss" ] && pass "기존 잡($jobs)이 그대로 보인다" || fail "기존 잡이 그대로 보인다 (안 보이는 잡:$miss)"

p8080=$(docker inspect -f '{{range (index .HostConfig.PortBindings "8080/tcp")}}{{.HostPort}}{{end}}' jenkins 2>/dev/null)
p50000=$(docker inspect -f '{{range (index .HostConfig.PortBindings "50000/tcp")}}{{.HostPort}}{{end}}' jenkins 2>/dev/null)
[ "$p8080 $p50000" = "8080 50000" ] && pass "포트 8080, 50000 이 그대로 열려 있다" \
  || fail "포트 8080, 50000 이 그대로 열려 있다 (지금: 8080→${p8080:-없음}, 50000→${p50000:-없음})"
expect "재시작 정책이 unless-stopped 다" test "$(docker inspect -f '{{.HostConfig.RestartPolicy.Name}}' jenkins 2>/dev/null)" = unless-stopped
env=$(docker inspect -f '{{range .Config.Env}}{{println .}}{{end}}' jenkins 2>/dev/null)
grep -qxF "JAVA_OPTS=$opts" <<< "$env" && grep -qx 'TZ=Asia/Seoul' <<< "$env" && pass "원래 환경 변수(JAVA_OPTS, TZ)를 그대로 가지고 있다" \
  || fail "원래 환경 변수(JAVA_OPTS, TZ)를 그대로 가지고 있다 (옛 컨테이너의 docker inspect 결과에서 Env 를 확인했나요?)"
finish
