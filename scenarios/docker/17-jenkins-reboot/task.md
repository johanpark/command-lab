# 재부팅 후 Jenkins 가 안 떠요

어젯밤 커널 보안 패치를 적용하고 EC2 서버를 `sudo reboot` 했습니다. 아침에 출근해 보니 **Jenkins 에 접속이 안 돼요.** 같은 서버의 `node-exporter` 컨테이너는 멀쩡히 떠 있습니다.

> 지난주에 다른 담당자가 Jenkins 데이터가 커져서 **EBS 볼륨을 하나 더 붙이고** `/data` 로 옮겼다고 했어요. 인수인계 메모에는 "mount 해서 옮겼음" 한 줄뿐…
> 실습 환경에서는 EBS 디스크가 `/dev/nvme1n1` 대신 `/dev/loop숫자` 로 보여요. 디스크 레이블은 `jenkins-data` 입니다.

## 목표
1. Jenkins 데이터 디스크를 **`/data` 에 다시 붙이세요.**
2. 다음 재부팅 때 자동으로 붙도록 **`/etc/fstab`** 에 등록하세요. 장치 이름(`/dev/...`) 대신 **UUID** 를 쓰고, 디스크가 없어도 서버가 부팅되도록 **`nofail`** 옵션을 넣으세요.
3. `jenkins` 컨테이너를 다시 띄우고, 다음 재부팅에도 **자동으로 뜨게** 재시작 정책을 바꾸세요. (컨테이너는 다시 만들지 않아도 돼요)
4. Jenkins 에 **기존 잡이 그대로** 보여야 합니다.

## 써볼 명령어
| 명령어 | 하는 일 |
|---|---|
| `docker ps -a` | 꺼진 컨테이너까지 보기 (`Exited (143)` = 종료 신호를 받고 꺼짐) |
| `docker inspect jenkins --format '{{.HostConfig.RestartPolicy.Name}}'` | 재시작 정책 |
| `docker inspect jenkins --format '{{json .Mounts}}'` | 어느 폴더를 데이터로 쓰는지 |
| `df -h /data` / `findmnt /data` | `/data` 가 어느 디스크인지 |
| `lsblk` / `sudo blkid` | 붙어 있는 디스크와 UUID·레이블 |
| `sudo mount /dev/장치 /data` / `sudo mount -a` | 붙이기 / fstab 대로 전부 붙이기 |
| `sudo findmnt --verify` | fstab 문법 검사 |
| `docker update --restart unless-stopped 이름` | 컨테이너를 다시 만들지 않고 재시작 정책 바꾸기 |
