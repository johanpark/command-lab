# 해설

```bash
cat ~/plugin-advisory.txt
docker exec jenkins jenkins-plugin-cli --view-security-warnings     # 취약한 3개 확인

# 고쳐진 버전을 정확히, JENKINS_HOME/plugins 에 설치
docker exec jenkins jenkins-plugin-cli -d /var/jenkins_home/plugins \
  --plugins git:5.2.2 credentials:1337.2 script-security:1369.3

docker restart jenkins                                               # 재시작해야 반영
docker logs jenkins | grep -E 'SEVERE|fully up'
curl -s 'localhost:8080/pluginManager/api/json?depth=1' \
  | jq -r '.plugins[] | "\(.shortName) \(.version) active=\(.active)"'
```

## 이번 문제의 함정 세 개
1. **설치 위치.** `jenkins-plugin-cli` 의 기본 위치는 `/usr/share/jenkins/ref/plugins`. 이건 Dockerfile 에서 `RUN jenkins-plugin-cli ...` 로 **이미지에 플러그인을 넣을 때** 쓰는 곳이에요. 컨테이너가 시작할 때 ref 에서 JENKINS_HOME 으로 **없는 파일만** 복사하기 때문에, 이미 설치된 플러그인은 안 바뀝니다. 돌고 있는 서버를 고칠 땐 `-d /var/jenkins_home/plugins`.
2. **최신 ≠ 설치 가능.** 플러그인마다 필요한 최소 Jenkins 버전(`Jenkins-Version`)이 있어요. "그냥 다 최신으로" 하면 거절되거나, 억지로 넣으면 시작할 때 `Failed Loading plugin ... Jenkins (x) or higher required` 로 **플러그인이 통째로 꺼지고**, 그걸 쓰는 잡이 전부 깨집니다. 보안 패치는 **권고문의 고쳐진 버전**을 기준으로.
3. **재시작.** 플러그인 jar 는 시작할 때 로드돼요. 파일만 바꾸면 화면과 API 는 옛 버전 그대로입니다.

## 실제 서버에서는
- 웹 UI: **Jenkins 관리 → Plugins → Updates** 에서 보안 경고가 빨간 배너로 보이고, 체크 후 설치 → "설치 후 재시작" 을 고릅니다. 위 과정이 그대로 일어나는 거예요.
- 인터넷이 막힌 서버라면 `.hpi` 파일을 받아 `$JENKINS_HOME/plugins/이름.jpi` 로 넣고 재시작.
- 업데이트 **전에** 지금 버전 목록을 남겨 두면 롤백이 쉬워요:
  ```bash
  curl -s -u admin:API토큰 'http://localhost:8080/pluginManager/api/json?depth=1' \
    | jq -r '.plugins[] | "\(.shortName):\(.version)"' | sort > plugins-before.txt
  ```
- 이 목록을 그대로 `plugins.txt` 로 써서 **Dockerfile 로 이미지를 만들어 두면** (`FROM jenkins/jenkins:2.492.3-lts` + `COPY plugins.txt` + `RUN jenkins-plugin-cli -f plugins.txt`) 새 서버도 같은 구성으로 바로 띄울 수 있어요.
- 재시작은 실행 중인 빌드가 없을 때: `http://서버:8080/safeRestart` 는 빌드가 끝나기를 기다렸다가 재시작합니다.
