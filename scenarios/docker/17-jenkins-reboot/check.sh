#!/usr/bin/env bash
source /opt/cmdlab/lib/helpers.sh
dev=$(secret_get dev); uuid=$(secret_get uuid); jobs=$(secret_get jobs)

src=$(findmnt -n -o SOURCE --target /data 2>/dev/null | head -n 1)
[ "$src" = "$dev" ] && pass "EBS 데이터 디스크(jenkins-data)가 /data 에 붙어 있다" \
  || fail "EBS 데이터 디스크(jenkins-data)가 /data 에 붙어 있다 (지금 /data: ${src:-루트 디스크의 빈 폴더}. lsblk, sudo blkid)"

line=$(findmnt -s -n -o SOURCE,FSTYPE,OPTIONS --target /data 2>/dev/null | grep -v '^$' | head -n 1)
fsrc=${line%% *}
if [ -z "$line" ] || [ "$(findmnt -s -n -o TARGET /data 2>/dev/null)" != /data ]; then
  fail "/etc/fstab 에 /data 항목이 UUID 로 들어 있다 (항목이 없어요)"
else
  case "$fsrc" in
    UUID=*|LABEL=*)
      if [ "$(blkid -t "$fsrc" -o device 2>/dev/null | head -n 1)" = "$dev" ]; then pass "/etc/fstab 에 /data 항목이 UUID 로 들어 있다"
      else fail "/etc/fstab 에 /data 항목이 UUID 로 들어 있다 ($fsrc 에 해당하는 디스크가 jenkins-data 가 아니에요)"; fi ;;
    *) fail "/etc/fstab 에 /data 항목이 UUID 로 들어 있다 (지금: $fsrc. /dev/... 장치 이름은 재부팅 때 바뀔 수 있어요)" ;;
  esac
  grep -qw nofail <<< "${line##* }" && pass "fstab 항목에 nofail 이 있다" \
    || fail "fstab 항목에 nofail 이 있다 (디스크가 없을 때 서버 부팅이 멈추지 않게)"
fi
expect "fstab 문법이 올바르다 (findmnt --verify)" findmnt --verify --tab-file /etc/fstab

st=$(docker inspect -f '{{.State.Running}}' jenkins 2>/dev/null)
expect "jenkins 컨테이너가 실행 중이다" test "$st" = true
pol=$(docker inspect -f '{{.HostConfig.RestartPolicy.Name}}' jenkins 2>/dev/null)
case "$pol" in
  unless-stopped|always) pass "jenkins 의 재시작 정책이 재부팅 후에도 뜨는 값이다 ($pol)" ;;
  *) fail "jenkins 의 재시작 정책이 재부팅 후에도 뜨는 값이다 (지금: ${pol:-없음})" ;;
esac
jl=""
if [ "$st" = true ]; then
  for i in $(seq 1 20); do
    jl=$(curl -s --max-time 2 http://127.0.0.1:8080/api/json 2>/dev/null | jq -r '.jobs[].name' 2>/dev/null)
    curl -s -o /dev/null --max-time 2 http://127.0.0.1:8080/login && break
    sleep 0.5
  done
fi
ok=1; for j in $jobs; do grep -qx "$j" <<< "$jl" || ok=0; done
[ "$ok" = 1 ] && pass "Jenkins 에 기존 잡($jobs)이 보인다" \
  || fail "Jenkins 에 기존 잡이 보인다 (빈 /data 를 보고 떴나요? 디스크를 붙인 뒤 Jenkins 를 다시 시작해야 해요)"
mnt=$(docker inspect -f '{{range .Mounts}}{{if eq .Destination "/var/jenkins_home"}}{{.Source}}{{end}}{{end}}' jenkins 2>/dev/null)
expect "Jenkins 데이터는 여전히 /data/jenkins_home 이다" test "$mnt" = /data/jenkins_home
finish
