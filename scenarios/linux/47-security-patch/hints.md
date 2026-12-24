`apt list --upgradable` 이 비어 있다면 목록이 오래된 거예요. `sudo apt update` 부터. 그다음 `apt list --upgradable` 에 5개가 보여야 해요.
---
업그레이드 **전에** 고정하세요: `sudo apt-mark hold docker-ce containerd.io` → `apt-mark showhold`. 하나만 하면 다른 하나가 올라가요 (둘 다 올라가면 Docker 데몬이 재시작됨).
---
`sudo apt-get upgrade` 를 했더니 **`The following packages have been kept back: linux-image-aws`** 가 나왔나요? 새 커널은 **새 패키지**(`linux-image-6.8.0-XXXX-aws`)를 설치해야 해서, 새 패키지를 안 까는 `apt-get upgrade` 는 건너뛰어요. `sudo apt full-upgrade` (또는 `sudo apt upgrade`, `sudo apt-get dist-upgrade`) 를 쓰세요.
---
`dpkg -l 'linux-image*'` 에 옛 커널(1015)과 새 커널이 **둘 다** `ii` 로 있어야 정상이에요. `/var/run/reboot-required` 가 생겼고, `cat /var/run/reboot-required.pkgs` 에 새 커널 패키지 이름이 있어요. `linux-image-` 를 뺀 나머지가 `uname -r` 에 나올 값입니다.
