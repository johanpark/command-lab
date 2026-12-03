# Jenkins 플러그인 보안 업데이트

Jenkins 본체는 지난번에 2.492.3 LTS 로 올렸는데, 이번엔 **플러그인** 보안 권고가 나왔어요.

```
~/plugin-advisory.txt   ← 취약한 플러그인과 고쳐진 버전
```

> Jenkins 는 `jenkins` 컨테이너(`jenkins/jenkins:2.492.3-lts`), 데이터는 `jenkins_home` 볼륨(`/var/jenkins_home`)에 있어요.
> 이미지 안에 플러그인 설치 도구 **`jenkins-plugin-cli`** 가 들어 있습니다. 실습 환경은 인터넷이 막혀 있어서 이미지 안의 오프라인 업데이트 센터에서 받아요.
> 실습용이라 로그인 없이 `curl` 로 API 를 볼 수 있어요.

## 목표
1. 권고문의 플러그인 **3개**를 모두 **고쳐진 버전 이상**으로 올리세요.
2. Jenkins 가 **실제로 새 버전을 쓰고 있어야** 합니다 (`/pluginManager/api/json` 에 새 버전이 보여야 해요).
3. 모든 플러그인이 **정상 로드**돼야 합니다. 로드에 실패한 플러그인이 있으면 안 돼요.
4. 다른 플러그인은 지우지 마세요. 잡과 데이터도 그대로여야 해요.

## 써볼 명령어
| 명령어 | 하는 일 |
|---|---|
| `curl -s 'localhost:8080/pluginManager/api/json?depth=1' \| jq -r '.plugins[] \| "\(.shortName) \(.version)"'` | 지금 Jenkins 가 쓰는 플러그인과 버전 |
| `docker exec jenkins jenkins-plugin-cli --view-security-warnings` | 설치된 플러그인 중 보안 경고가 있는 것 |
| `docker exec jenkins jenkins-plugin-cli --available-updates` | 업데이트할 수 있는 플러그인 |
| `docker exec jenkins jenkins-plugin-cli --plugins 이름:버전 ... -d 폴더` | 플러그인 설치 (`-d` 를 안 주면 기본 폴더에 설치돼요) |
| `docker exec jenkins ls -l /var/jenkins_home/plugins` | 플러그인 파일 |
| `docker restart jenkins` | Jenkins 재시작 |
| `docker logs jenkins \| grep -E 'SEVERE\|fully up'` | 시작할 때 실패한 플러그인 |
