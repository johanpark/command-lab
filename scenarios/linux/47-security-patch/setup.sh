#!/usr/bin/env bash
source /opt/cmdlab/lib/helpers.sh
set -e
# 사내 미러(file:/opt/repo)를 흉내 낸다. 패키지는 전부 실습용 가짜(.deb 안에 문서 파일만 있음)
old=1015
new=$(rand_int 1017 1021)
secret_set kernel "6.8.0-$new-aws"
R=/opt/repo; B=$(mktemp -d)
mkdir -p "$R"
# mkdeb 이름 버전 "Depends" 설명 [postinst 내용]
mkdeb() {
  local n=$1 v=$2 dep=$3 desc=$4 post=${5:-} d="$B/$1_$2"
  mkdir -p "$d/DEBIAN" "$d/usr/share/doc/$n"
  { echo "Package: $n"; echo "Version: $v"; echo "Architecture: all"; echo "Maintainer: Internal Mirror <infra@example.com>"
    echo "Section: admin"; echo "Priority: optional"; [ -n "$dep" ] && echo "Depends: $dep"; echo "Description: $desc"; } > "$d/DEBIAN/control"
  echo "$n $v (command-lab 실습용 가짜 패키지)" > "$d/usr/share/doc/$n/README"
  if [ -n "$post" ]; then printf '#!/bin/sh\nset -e\n%s\n' "$post" > "$d/DEBIAN/postinst"; chmod 755 "$d/DEBIAN/postinst"; fi
  case $n in linux-image-6.8.0-*) mkdir -p "$d/boot"; echo "fake kernel $n" > "$d/boot/vmlinuz-${n#linux-image-}";; esac
  dpkg-deb --root-owner-group -Zgzip --build "$d" "$R/${n}_${v//:/%3a}_all.deb" >/dev/null
}
kpost='if [ "$1" = configure ]; then touch /var/run/reboot-required; echo "$DPKG_MAINTSCRIPT_PACKAGE" >> /var/run/reboot-required.pkgs; echo "*** System restart required ***"; fi'
for k in $old $new; do
  mkdeb "linux-image-6.8.0-$k-aws" "6.8.0-$k.$((k - 998))" "" "Signed kernel image aws" "$kpost"
  mkdeb linux-image-aws "6.8.0.$k.$((k - 998))" "linux-image-6.8.0-$k-aws" "Linux kernel image for AWS systems (meta)"
done
dpost='echo "docker.service 를 재시작합니다... 실행 중인 컨테이너가 모두 중지됩니다" >&2; date >> /var/log/docker-restarted.log'
mkdeb containerd.io 1.7.22-1 "" "An open and reliable container runtime" "$dpost"
mkdeb containerd.io 1.7.24-1 "" "An open and reliable container runtime" "$dpost"
mkdeb docker-ce 5:27.3.1-1~ubuntu.24.04~noble "containerd.io (>= 1.6.24)" "Docker: the open-source application container engine" "$dpost"
mkdeb docker-ce 5:27.4.0-1~ubuntu.24.04~noble "containerd.io (>= 1.6.24)" "Docker: the open-source application container engine" "$dpost"
mkdeb amazon-ssm-agent 3.3.987.0-1 "" "Amazon SSM Agent"
mkdeb amazon-ssm-agent 3.3.1142.0-1 "" "Amazon SSM Agent"
mkdeb ec2-instance-connect 1.1.17-0ubuntu1 "" "Configures ssh daemon to accept EC2 Instance Connect ssh keys"
mkdeb ec2-instance-connect 1.1.19-0ubuntu1 "" "Configures ssh daemon to accept EC2 Instance Connect ssh keys"
rm -rf "$B"

# 지금 설치된 상태: 전부 옛 버전
dpkg -i "$R"/linux-image-6.8.0-$old-aws_*.deb "$R"/linux-image-aws_6.8.0.$old.*.deb "$R"/containerd.io_1.7.22-1_*.deb \
  "$R"/docker-ce_5%3a27.3.1-*.deb "$R"/amazon-ssm-agent_3.3.987.0-1_*.deb "$R"/ec2-instance-connect_1.1.17-*.deb >/dev/null 2>&1
rm -f /var/run/reboot-required /var/run/reboot-required.pkgs /var/log/docker-restarted.log

# 저장소 색인 (Packages, Release)
cd "$R"
for f in *.deb; do
  dpkg-deb -f "$f"
  echo "Filename: ./$f"
  echo "Size: $(stat -c %s "$f")"
  echo "MD5sum: $(md5sum "$f" | cut -d' ' -f1)"
  echo "SHA256: $(sha256sum "$f" | cut -d' ' -f1)"
  echo
done > Packages
gzip -9kf Packages
{ echo "Origin: internal-mirror"; echo "Label: internal-mirror"; echo "Suite: noble-security"; echo "Codename: noble"
  echo "Date: $(date -Ru)"; echo "Architectures: all amd64 arm64"; echo "SHA256:"
  for f in Packages Packages.gz; do echo " $(sha256sum "$f" | cut -d' ' -f1) $(stat -c %s "$f") $f"; done; } > Release
chmod -R a+rX "$R"
# 인터넷 저장소 대신 사내 미러만 보게
mkdir -p /etc/apt/disabled
mv /etc/apt/sources.list.d/*.sources /etc/apt/disabled/ 2>/dev/null || :
echo "deb [trusted=yes] file:/opt/repo ./" > /etc/apt/sources.list.d/internal-mirror.list
rm -rf /var/lib/apt/lists/*

cat > "$H/patch-notice.txt" <<'TXT'
[인프라팀] 이번 주 보안 패치 안내 (jenkins-prod-01)

- 사내 미러에 보안 업데이트가 올라왔습니다. 커널 포함 전부 적용해 주세요.
- 단, docker-ce / containerd.io 는 이번에 올리지 마세요.
  업그레이드하면 Docker 데몬이 재시작되면서 Jenkins 와 빌드 컨테이너가 전부 내려갑니다.
  다음 정기 점검 때 따로 올릴 예정이니, 그때까지 실수로 올라가지 않게 고정(hold)해 두세요.
- 재부팅은 오늘 밤 점검 시간에 합니다. 지금은 재부팅하지 말고,
  재부팅 후에 확인할 새 커널 버전(uname -r 에 나올 값)을 ~/answer.txt 에 적어 주세요.
TXT
give "$H/patch-notice.txt"
