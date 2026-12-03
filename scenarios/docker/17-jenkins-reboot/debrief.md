# 해설

```bash
docker ps -a                                   # jenkins: Exited (143), node-exporter: Up
docker inspect jenkins --format '{{.HostConfig.RestartPolicy.Name}}'   # no
docker inspect jenkins --format '{{json .Mounts}}'                    # /data/jenkins_home
df -h /data                                    # 루트 디스크 → 데이터 디스크가 안 붙어 있음

sudo blkid                                     # LABEL="jenkins-data" UUID="..."
UUID=$(sudo blkid -t LABEL=jenkins-data -s UUID -o value)
echo "UUID=$UUID  /data  ext4  defaults,nofail  0  2" | sudo tee -a /etc/fstab
sudo findmnt --verify
sudo mount -a && df -h /data && ls /data/jenkins_home

docker update --restart unless-stopped jenkins
docker start jenkins
curl -s localhost:8080/api/json | jq -r '.jobs[].name'
```

## 원인은 두 개였어요
| | 원인 | 재부팅 전엔 왜 괜찮았나 |
|---|---|---|
| 1 | jenkins 의 재시작 정책이 `no` | 한 번 띄운 뒤로 꺼진 적이 없어서 |
| 2 | 데이터 디스크를 `mount` 명령으로만 붙이고 fstab 에 등록 안 함 | mount 는 **메모리에만** 있는 상태라 재부팅하면 사라짐 |

둘 다 **"지금은 돌아가는데 재부팅하면 깨지는"** 설정이에요. 보안 패치로 재부팅이 잦아지면 이런 숨은 문제가 한꺼번에 드러납니다.

## 재시작 정책
| 정책 | 프로세스가 죽으면 | 서버/도커 재시작 후 | `docker stop` 한 뒤 재부팅하면 |
|---|---|---|---|
| `no` (기본값) | 그대로 꺼짐 | **안 뜸** | 안 뜸 |
| `on-failure` | 종료 코드가 0 이 아닐 때만 재시작 | 뜸 | 안 뜸 |
| `always` | 재시작 | 뜸 | **뜸** |
| `unless-stopped` | 재시작 | 뜸 | 안 뜸 (사람이 멈춘 건 존중) |

- `docker update --restart ...` 는 컨테이너를 **지우지 않고** 정책만 바꿔요.
- Docker 데몬 자체도 부팅 때 떠야 해요: 실제 서버에선 `sudo systemctl is-enabled docker` 가 `enabled` 인지 확인 (아니면 `sudo systemctl enable docker`).

## /etc/fstab 과 EBS
```
UUID=1b2c...  /data  ext4  defaults,nofail  0  2
│             │      │     │                │  └ 부팅 때 fsck 순서 (루트=1, 나머지=2, 안 함=0)
│             │      │     │                └ dump 백업 (안 씀=0)
│             │      │     └ nofail: 디스크가 없어도 부팅을 계속
│             │      └ 파일 시스템 종류
│             └ 붙일 위치
└ 어떤 디스크인지
```
- **UUID 를 쓰는 이유**: Nitro 기반 EC2 에선 EBS 가 `/dev/nvme1n1`, `/dev/nvme2n1` 처럼 보이는데, **붙인 순서에 따라 재부팅 때 번호가 바뀔 수 있어요.** UUID 는 파일 시스템에 새겨져 있어서 안 바뀝니다.
- **nofail 을 쓰는 이유**: 볼륨을 떼어 냈거나 이름이 바뀌어서 못 찾으면, nofail 이 없을 때 서버가 **emergency mode 로 부팅이 멈춰요.** EC2 는 콘솔로 직접 들어갈 수 없어서 복구가 아주 번거롭습니다. (AWS 공식 문서도 nofail 을 권장)
- fstab 을 고친 뒤엔 **재부팅 전에 반드시** `sudo findmnt --verify` 와 `sudo umount /data && sudo mount -a` 로 확인하세요. fstab 오타는 다음 재부팅 때 터집니다.

## 순서가 중요해요
디스크를 붙이기 **전에** `docker start jenkins` 를 하면, Docker 는 없는 `/data/jenkins_home` 을 root 소유로 만들어 버리고 Jenkins(uid 1000)는 `Wrong volume permissions?` 로 바로 죽어요. 여기서 권한만 고쳐서 띄우면 Jenkins 는 빈 폴더를 보고 **처음 설치한 것처럼** 초기 설정 화면을 띄웁니다. 에러 메시지만 보고 고치지 말고 **왜 폴더가 비어 있는지**부터 확인하세요. 그 뒤에 디스크를 붙여도 컨테이너는 계속 예전 빈 폴더를 보고 있어서 `docker restart jenkins` 해야 데이터가 보여요.

## 커널 패치 재부팅 체크리스트
1. 재부팅 **전**: `docker ps --format '{{.Names}} {{.Status}}'` 저장, `docker inspect -f '{{.Name}} {{.HostConfig.RestartPolicy.Name}}' $(docker ps -q)` 로 정책 확인, `findmnt --verify`, `df -h` 저장
2. 재부팅 **후**: `uname -r` (새 커널인지), `df -h` 비교, `docker ps -a` 비교, 서비스 헬스 체크
