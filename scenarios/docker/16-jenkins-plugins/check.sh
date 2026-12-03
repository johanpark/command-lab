#!/usr/bin/env bash
source /opt/cmdlab/lib/helpers.sh
jobs=$(secret_get jobs)
ge() { [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | head -n 1)" = "$2" ]; }   # $1 >= $2

expect "jenkins 컨테이너가 jenkins/jenkins:2.492.3-lts 로 실행 중이다" \
  test "$(docker inspect -f '{{.State.Running}} {{.Config.Image}}' jenkins 2>/dev/null)" = "true jenkins/jenkins:2.492.3-lts"
api=""
for i in $(seq 1 20); do
  api=$(curl -s --max-time 2 'http://127.0.0.1:8080/pluginManager/api/json?depth=1' 2>/dev/null)
  jq -e .plugins <<< "$api" >/dev/null 2>&1 && break; sleep 0.5
done
running() { jq -r --arg n "$1" '.plugins[] | select(.shortName == $n) | .version' <<< "$api" 2>/dev/null; }

while read -r n fixed; do
  v=$(running "$n")
  if [ -n "$v" ] && ge "$v" "$fixed"; then pass "$n 이 $fixed 이상으로 올라가 실행 중이다 (지금 $v)"; continue; fi
  why="지금 Jenkins 가 쓰는 버전: ${v:-없음}"
  home=$(docker exec jenkins sed -n 's/^Plugin-Version: //p' "/var/jenkins_home/plugins/$n.jpi" 2>/dev/null)
  ref=$(docker exec jenkins sed -n 's/^Plugin-Version: //p' "/usr/share/jenkins/ref/plugins/$n.jpi" 2>/dev/null)
  if [ -n "$home" ] && [ "$home" != "$v" ]; then why="$why. 파일은 $home 인데 Jenkins 가 아직 옛 버전을 쓰고 있어요. 재시작했나요?"
  elif [ -n "$ref" ] && [ "$ref" != "$v" ]; then why="$why. $ref 는 /usr/share/jenkins/ref/plugins 에 깔렸어요. 실제로 쓰는 곳은 JENKINS_HOME/plugins"; fi
  fail "$n 이 $fixed 이상으로 올라가 실행 중이다 ($why)"
done < /opt/cmdlab/secret/fixed

bad=$(jq -r '.plugins[] | select(.active != true) | "\(.shortName) \(.version)(Jenkins \(.requiredCoreVersion) 필요)"' <<< "$api" 2>/dev/null | paste -sd, -)
if [ -z "$api" ]; then fail "모든 플러그인이 정상 로드됐다 (Jenkins 가 응답하지 않아요)"
elif [ -z "$bad" ]; then pass "모든 플러그인이 정상 로드됐다"
else fail "모든 플러그인이 정상 로드됐다 (로드 실패: $bad. docker logs jenkins | grep SEVERE)"; fi

miss=""
while read -r n v; do [ -n "$(running "$n")" ] || miss="$miss $n"; done < /opt/cmdlab/secret/before
[ -z "$miss" ] && pass "다른 플러그인은 지워지지 않았다" || fail "다른 플러그인은 지워지지 않았다 (없어진 플러그인:$miss)"

mnt=$(docker inspect -f '{{range .Mounts}}{{if eq .Destination "/var/jenkins_home"}}{{.Name}}{{end}}{{end}}' jenkins 2>/dev/null)
jl=$(curl -s --max-time 3 http://127.0.0.1:8080/api/json 2>/dev/null | jq -r '.jobs[].name' 2>/dev/null)
ok=1; for j in $jobs; do grep -qx "$j" <<< "$jl" || ok=0; done
[ "$mnt" = jenkins_home ] && [ "$ok" = 1 ] && pass "jenkins_home 볼륨과 기존 잡이 그대로다" \
  || fail "jenkins_home 볼륨과 기존 잡이 그대로다 (컨테이너를 다시 만들었다면 -v jenkins_home:/var/jenkins_home 를 확인)"
finish
