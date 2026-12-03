# 해설

```bash
cat ~/security-advisory.txt                        # LTS 2.492.3 으로 올려야 함
curl -sI localhost:8080 | grep X-Jenkins           # 지금 2.479.3

# 1. 지우기 전에 실행 옵션 기록
docker inspect jenkins --format '{{json .Config.Env}}'
docker inspect jenkins --format '{{json .HostConfig.PortBindings}} {{.HostConfig.RestartPolicy.Name}}'
docker inspect jenkins --format '{{range .Mounts}}{{.Type}} {{.Name}} -> {{.Destination}}{{end}}'

# 2. 멈추고 백업
docker stop jenkins
mkdir -p ~/backup
docker run --rm -v jenkins_home:/var/jenkins_home:ro -v ~/backup:/backup busybox \
  tar czf /backup/jenkins_home-$(date +%F).tar.gz -C /var/jenkins_home .
tar tzf ~/backup/jenkins_home-*.tar.gz | grep -E '^\./(config.xml|secrets/|jobs/[^/]+/config.xml)'

# 3. 같은 옵션 + 새 이미지
docker rm jenkins
docker run -d --name jenkins -p 8080:8080 -p 50000:50000 \
  -v jenkins_home:/var/jenkins_home --restart unless-stopped \
  -e JAVA_OPTS="-Xmx768m -Duser.timezone=Asia/Seoul" -e TZ=Asia/Seoul \
  jenkins/jenkins:2.492.3-lts

# 4. 확인
docker logs jenkins | grep -E 'Upgrading Jenkins|fully up'
curl -sI localhost:8080 | grep X-Jenkins
curl -s localhost:8080/api/json | jq -r '.jobs[].name'
```

## Docker 로 띄운 Jenkins 업그레이드의 핵심
- Jenkins 의 **모든 상태(잡, 설정, 플러그인, 비밀키, 빌드 기록)는 `JENKINS_HOME`** 에 있어요. 컨테이너는 지우고 다시 만들어도 되는 껍데기입니다.
- 그래서 업그레이드 = **같은 볼륨을 붙여서 새 이미지로 다시 띄우기**. Jenkins 가 시작하면서 데이터를 새 버전 형식으로 옮깁니다 (`Upgrading Jenkins. The last running version was ...`).
- 그 마이그레이션은 **되돌릴 수 없어요.** 옛 이미지로 다시 띄워도 안 될 수 있으니 (`Downgrades are not supported`) **롤백 수단은 백업뿐**입니다.

## 태그 고르기
| 태그 | 뜻 | 운영 서버에 |
|---|---|---|
| `jenkins/jenkins:2.492.3-lts` | 정확한 LTS 버전 | ✅ 권장. 언제 띄워도 같은 버전 |
| `jenkins/jenkins:lts` | "지금의 최신 LTS" | ⚠️ 재시작·재배포 때 몰래 버전이 바뀜 |
| `jenkins/jenkins:latest` | 최신 **weekly** | ❌ 매주 나오는 개발 버전. LTS 와 다른 줄기 |
| `...-lts-jdk21` 등 | 같은 버전, 다른 Java | 플러그인 호환성 확인 후 |

## 놓치기 쉬운 것
- `-v jenkins_home:/var/jenkins_home` 를 빼먹으면 이미지의 `VOLUME` 때문에 **이름 없는 새 볼륨**이 생기고, Jenkins 는 처음 설치한 것처럼 초기 설정(`initialAdminPassword`) 화면을 띄웁니다. 데이터가 사라진 게 아니라 **다른 볼륨을 보고 있는 것**이니 당황하지 말고 컨테이너를 다시 만드세요.
- `-p 50000:50000` 은 에이전트(빌드 노드)가 붙는 포트. 빼먹으면 화면은 멀쩡한데 에이전트가 전부 오프라인이 됩니다.
- `--restart` 를 빼먹으면 다음 재부팅 때 Jenkins 가 안 떠요.
- 백업을 tar 로 할 땐 Jenkins 를 **멈추고** 하세요. 실제 서버에선 `jenkins_home` 이 수십 GB 일 수 있어서, 보통 **EBS 스냅샷**(`aws ec2 create-snapshot`)을 함께 떠 둡니다.

## 실제 서버에서 하는 순서
1. 권고문 확인 → LTS changelog / **업그레이드 가이드**(Upgrade Guide) 읽기
2. `docker pull jenkins/jenkins:<버전>-lts` (미리 받아 두면 중단 시간이 짧아져요)
3. 실행 중인 빌드 확인 → **Prepare for Shutdown** (새 빌드 막기)
4. `docker stop` → 백업(tar 또는 EBS 스냅샷)
5. `docker rm` → 같은 옵션으로 `docker run` (옵션은 `docker compose` 파일로 관리하면 실수가 없어요)
6. 로그·버전·잡·에이전트 연결 확인 → **플러그인 업데이트** (다음 문제)
