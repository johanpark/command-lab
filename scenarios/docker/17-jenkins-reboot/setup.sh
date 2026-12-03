#!/usr/bin/env bash
source /opt/cmdlab/lib/helpers.sh
source /usr/local/lib/lab-docker.sh
set -e
wait_docker
ensure_busybox
build_fake_jenkins 2.492.3 jenkins/jenkins:2.492.3-lts

# 추가 EBS 볼륨 흉내: 파일로 만든 ext4 디스크를 loop 장치로 붙인다
mkdir -p /var/lib/cmdlab /data
img=/var/lib/cmdlab/ebs-jenkins-data.img
# loop 장치는 호스트 전체가 같이 쓴다. 예전 실습이 비정상 종료돼 남긴 것이 있으면 정리
# (아직 쓰는 중인 장치는 -d 해도 마지막 사용자가 닫을 때 풀리므로 안전하다)
losetup -l -n -O NAME,BACK-FILE 2>/dev/null | awk -v f="$img" 'index($0, f) { print $1 }' | xargs -r -n1 losetup -d 2>/dev/null || :
truncate -s 96M "$img"
mkfs.ext4 -q -L jenkins-data "$img"
for i in 1 2 3 4 5; do
  dev=$(losetup -f)
  [ -b "$dev" ] || mknod "$dev" b 7 "${dev#/dev/loop}"
  mount -o "loop=$dev" "$img" /data 2>/dev/null && break
  dev=""; sleep 0.5
done
[ -n "$dev" ] || { echo "loop 장치를 붙이지 못했어요" >&2; exit 1; }
secret_set dev "$dev"
secret_set uuid "$(blkid -s UUID -o value "$dev")"
# 재부팅 흉내로 umount 한 뒤에도 장치가 남아 있도록 잡아 둔다 (실습 컨테이너가 사라지면 같이 풀린다)
setsid sh -c 'exec sleep infinity' < "$dev" > /dev/null 2>&1 &
mkdir -p /data/jenkins_home
chown 1000:1000 /data/jenkins_home
jobs=$(printf '%s\n' deploy-api build-frontend nightly-backup release-mobile integration-test sonar-scan | shuf -n 3 | tr '\n' ' ')
secret_set jobs "$jobs"
seed_jenkins_home /data/jenkins_home jenkins/jenkins:2.492.3-lts "$jobs" "git:5.2.2 credentials:1337.2 $JENKINS_BASE_PLUGINS"

cat > /etc/fstab <<'TXT'
# /etc/fstab: static file system information.
# (실습 환경: 루트 파일 시스템은 컨테이너가 관리해서 여기엔 없어요)
#
# <file system>  <mount point>  <type>  <options>  <dump>  <pass>
TXT
docker run -d --name jenkins -p 8080:8080 -p 50000:50000 -v /data/jenkins_home:/var/jenkins_home \
  -e TZ=Asia/Seoul jenkins/jenkins:2.492.3-lts >/dev/null
docker run -d --name node-exporter --restart always -p 9100:9100 busybox \
  sh -c 'mkdir -p /www && echo "node_up 1" > /www/metrics && exec httpd -f -p 9100 -h /www' >/dev/null
wait_jenkins

# --- 재부팅 흉내: dockerd 를 내렸다가(컨테이너 종료) 수동 mount 를 풀고 다시 올린다 ---
pkill -x dockerd
for i in $(seq 1 60); do pgrep -x dockerd >/dev/null || break; sleep 0.5; done
umount /data 2>/dev/null || umount -l /data
setsid dockerd >> /var/log/dockerd.log 2>&1 < /dev/null &
wait_docker
for i in $(seq 1 20); do [ "$(docker inspect -f '{{.State.Running}}' node-exporter 2>/dev/null)" = true ] && break; sleep 0.5; done
