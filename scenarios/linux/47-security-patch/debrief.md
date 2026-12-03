# 해설

```bash
cat ~/patch-notice.txt
sudo apt update                          # 목록부터 새로
apt list --upgradable                    # 5개: 커널 메타, docker-ce, containerd.io, ssm-agent, instance-connect
sudo apt-mark hold docker-ce containerd.io
apt-mark showhold
sudo apt full-upgrade                    # 커널 메타 패키지가 새 커널 패키지를 끌고 옴
apt list --upgradable                    # 남은 건 hold 한 2개뿐
dpkg -l 'linux-image*'                   # 옛 커널 + 새 커널 둘 다 ii
cat /var/run/reboot-required.pkgs        # linux-image-6.8.0-10XX-aws
echo 6.8.0-10XX-aws > ~/answer.txt
```

## apt upgrade 계열 비교
| 명령 | 새 패키지 설치 | 패키지 제거 | 커널 메타 업데이트 |
|---|---|---|---|
| `apt-get upgrade` | ✘ | ✘ | **kept back** (건너뜀) |
| `apt upgrade` | ✔ | ✘ | 됨 |
| `apt full-upgrade` = `apt-get dist-upgrade` | ✔ | ✔ (충돌 해결용) | 됨 |

Ubuntu 커널은 버전마다 **패키지 이름이 달라요** (`linux-image-6.8.0-1018-aws`). 그래서 "업그레이드" 라기보다 **새 커널을 하나 더 설치**하고, 메타 패키지(`linux-image-aws`)가 최신을 가리키게 바뀌는 구조입니다. 옛 커널이 남아 있어야 새 커널로 부팅이 안 될 때 돌아갈 수 있어요 (나중에 `apt autoremove` 가 오래된 것만 정리).

## hold 를 써야 하는 패키지
- `docker-ce`, `containerd.io`: 올라가면 postinst 가 **Docker 데몬을 재시작** → 컨테이너가 전부 내려갔다가 (재시작 정책에 따라) 다시 뜸. Jenkins 빌드 중이면 빌드가 깨져요.
- 정기 점검 때: `sudo apt-mark unhold docker-ce containerd.io` → `sudo apt install docker-ce containerd.io` → 확인 → 필요하면 다시 hold.
- 비슷한 후보: DB 서버 패키지(`mysql-server`, `postgresql-16`), 버전에 민감한 런타임(`nodejs`) 등.

## 재부팅이 필요한지 아는 법
```bash
ls /var/run/reboot-required && cat /var/run/reboot-required.pkgs   # Ubuntu/Debian
needs-restarting -r                                                 # Amazon Linux/RHEL (dnf-utils)
uname -r                                  # 지금 돌고 있는 커널
ls /boot/vmlinuz-*                        # 설치된 커널들
```
커널 보안 패치는 **재부팅해야 적용**됩니다. 설치만 하고 재부팅을 미루면 여전히 취약한 커널로 돌고 있어요. 재부팅 후엔 `uname -r` 이 새 버전인지 꼭 확인하세요 (→ 다음 문제: 재부팅 후 Jenkins 가 안 떠요).

## Amazon Linux 라면
| Ubuntu | Amazon Linux 2023 |
|---|---|
| `apt update && apt list --upgradable` | `dnf check-update` (보안만: `dnf updateinfo list --security`) |
| `apt-mark hold docker-ce` | `dnf versionlock add docker` (`python3-dnf-plugin-versionlock`) |
| `apt full-upgrade` | `dnf upgrade --security` 또는 `dnf upgrade` |
| `/var/run/reboot-required` | `needs-restarting -r` |
