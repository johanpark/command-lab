#!/usr/bin/env bash
source /opt/cmdlab/lib/helpers.sh
k=$(secret_get kernel)
# hold 된 패키지는 상태가 hi 로 보이므로 Status-Status(installed)로 본다
ver() { dpkg-query -W -f '${db:Status-Status} ${Version}' "$1" 2>/dev/null | awk '$1 == "installed" { print $2 }'; }
held=$(apt-mark showhold 2>/dev/null)
for p in docker-ce containerd.io; do
  grep -qx "$p" <<< "$held" && pass "$p 가 hold 돼 있다" || fail "$p 가 hold 돼 있다 (apt-mark showhold)"
done
[ "$(ver docker-ce)" = "5:27.3.1-1~ubuntu.24.04~noble" ] && [ "$(ver containerd.io)" = 1.7.22-1 ] \
  && pass "docker-ce, containerd.io 는 원래 버전 그대로다" \
  || fail "docker-ce, containerd.io 는 원래 버전 그대로다 (지금: docker-ce $(ver docker-ce), containerd.io $(ver containerd.io). 올라갔다면 Docker 가 재시작돼 Jenkins 가 내려갔어요)"
kv=$(ver linux-image-aws)
if [ -n "$(ver "linux-image-$k")" ] && [[ "$kv" == "6.8.0.$(cut -d- -f2 <<< "$k")."* ]]; then pass "새 커널이 설치됐다 (linux-image-$k)"
else fail "새 커널이 설치됐다 (linux-image-aws 가 아직 ${kv:-없음}. apt 가 kept back 한 패키지가 없는지 보세요)"; fi
[ "$(ver amazon-ssm-agent)" = 3.3.1142.0-1 ] && [ "$(ver ec2-instance-connect)" = 1.1.19-0ubuntu1 ] \
  && pass "나머지 보안 업데이트(amazon-ssm-agent, ec2-instance-connect)가 적용됐다" \
  || fail "나머지 보안 업데이트(amazon-ssm-agent, ec2-instance-connect)가 적용됐다 (apt list --upgradable)"
[ -n "$(ver linux-image-6.8.0-1015-aws)" ] && pass "지금 쓰는 옛 커널은 지우지 않았다" \
  || fail "지금 쓰는 옛 커널은 지우지 않았다 (새 커널로 부팅이 안 되면 돌아갈 곳이 없어요)"
expect_answer "answer.txt 에 재부팅 후 uname -r 에 나올 새 커널 버전을 적었다" "$k"
finish
