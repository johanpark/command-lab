# Jenkins LTS 보안 업그레이드

AWS EC2 서버에서 Docker 로 돌리는 사내 Jenkins 에 **보안 권고**가 나왔습니다. 오늘 안에 패치해야 해요.

```
~/security-advisory.txt   ← 권고문 (어떤 버전으로 올려야 하는지)
```

> 지금 Jenkins 는 `jenkins` 컨테이너(`jenkins/jenkins:2.479.3-lts`)로 떠 있고, 잡과 설정은 `jenkins_home` 볼륨에 있습니다.
> 실습 환경은 인터넷이 막혀 있어서 필요한 이미지는 **미리 받아 뒀어요** (`docker images`). 실제 서버라면 `docker pull jenkins/jenkins:버전` 부터 합니다.
> 실습용 Jenkins 는 가벼운 흉내 버전이라 진짜처럼 시작 로그와 API 만 응답해요.

## 목표
1. 업그레이드 전에 **`jenkins_home` 을 통째로 백업**하세요: `~/backup/` 에 `.tar.gz` 파일로 (예: `~/backup/jenkins_home-2026-12-03.tar.gz`).
2. 권고문에 맞는 **LTS 버전을 고정한 태그**(`jenkins/jenkins:2.492.3-lts`)로 `jenkins` 컨테이너를 다시 만드세요. `lts`, `latest` 같은 움직이는 태그는 안 돼요.
3. 새 컨테이너는 **기존 실행 옵션을 그대로** 가져야 합니다: 같은 볼륨, 포트(8080, 50000), 재시작 정책, 환경 변수(`JAVA_OPTS`, `TZ`).
4. 업그레이드 뒤에도 **기존 잡이 그대로** 보이고, `X-Jenkins` 헤더가 새 버전이어야 해요.

## 써볼 명령어
| 명령어 | 하는 일 |
|---|---|
| `curl -sI localhost:8080 \| grep X-Jenkins` | 지금 돌고 있는 Jenkins 버전 |
| `docker inspect jenkins` | 컨테이너를 만들 때 준 옵션 전부 (`Env`, `PortBindings`, `RestartPolicy`, `Mounts`) |
| `docker inspect jenkins --format '{{json .Config.Env}}'` | 원하는 항목만 보기 |
| `docker run --rm -v 볼륨:/data -v ~/backup:/backup busybox tar czf /backup/파일.tar.gz -C /data .` | 볼륨을 tar 로 백업 |
| `tar tzf 파일.tar.gz \| head` | 백업 파일 안 목록 확인 |
| `docker stop` / `docker rm` / `docker run -d ...` | 옛 컨테이너 내리고 새로 띄우기 |
| `docker logs -f jenkins` | 시작 로그 (`Jenkins is fully up and running` 까지) |
| `curl -s localhost:8080/api/json \| jq '.jobs[].name'` | 잡 목록 |
