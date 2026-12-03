# 보안 패치하되 Docker 는 건드리지 않기

Jenkins 를 Docker 로 돌리는 EC2 서버(Ubuntu)에 이번 주 보안 패치를 적용해야 해요. 먼저 인프라팀 공지를 읽어 보세요.

```
~/patch-notice.txt
```

> 이 서버는 인터넷 저장소 대신 **사내 미러**(`/etc/apt/sources.list.d/internal-mirror.list`)에서만 패키지를 받아요.
> 실습용 패키지라 실제로 커널이나 Docker 가 바뀌지는 않지만, apt 의 동작은 진짜와 같아요.

## 목표
1. 올릴 수 있는 패키지 목록을 **최신으로 받아서** 무엇이 올라가는지 확인하세요.
2. **`docker-ce` 와 `containerd.io`** 는 이번에 올리지 말고, 나중에도 실수로 올라가지 않게 **고정(hold)** 하세요.
3. 나머지는 **커널까지 전부** 올리세요. 지금 쓰는 옛 커널은 지우지 마세요.
4. 재부팅은 하지 말고, 재부팅 뒤 `uname -r` 에 나와야 할 **새 커널 버전**(예: `6.8.0-1015-aws`)을 `~/answer.txt` 에 적으세요.

## 써볼 명령어
| 명령어 | 하는 일 |
|---|---|
| `sudo apt update` | 저장소에서 패키지 목록 새로 받기 (이걸 해야 새 버전이 보여요) |
| `apt list --upgradable` | 올릴 수 있는 패키지 |
| `apt-cache policy 패키지` | 설치된 버전과 저장소 버전 비교 |
| `sudo apt-mark hold 패키지...` / `apt-mark showhold` | 고정 / 고정된 목록 (`unhold` 로 해제) |
| `sudo apt upgrade` / `sudo apt full-upgrade` | 업그레이드 (둘의 차이는 해설에서) |
| `dpkg -l 'linux-image*'` | 설치된 커널 |
| `cat /var/run/reboot-required.pkgs` | 재부팅이 필요하게 만든 패키지 |
