먼저 지금 상태부터: `cat ~/plugin-advisory.txt`, `docker exec jenkins jenkins-plugin-cli --view-security-warnings`. 권고문과 같은 3개가 나와야 해요.
---
`docker exec jenkins jenkins-plugin-cli --plugins git:5.2.2` 처럼 실행하고 출력의 **`Plugin download location`** 을 보세요. 그 폴더가 Jenkins 가 플러그인을 읽는 곳(`$JENKINS_HOME/plugins` = `/var/jenkins_home/plugins`)인가요?
기본 폴더 `/usr/share/jenkins/ref/plugins` 는 **이미지를 빌드할 때** 쓰는 곳이라, 이미 같은 플러그인이 있는 JENKINS_HOME 에는 반영되지 않아요. `-d /var/jenkins_home/plugins` 를 주세요.
---
버전을 빼고 `--plugins 이름` 만 쓰면 **최신 버전**을 받으려고 해요. 그런데 최신 버전이 Jenkins 2.492.3 보다 높은 본체를 요구하면 `requires a greater version of Jenkins` 로 거절돼요. 권고문의 **고쳐진 버전을 정확히** 적으세요: `--plugins 이름1:버전 이름2:버전 이름3:버전`
---
Jenkins 는 플러그인을 **시작할 때 한 번만** 읽어요. 파일을 바꾼 뒤 `docker restart jenkins` 를 하고, API 로 버전을 다시 확인하세요. `docker logs jenkins | grep SEVERE` 에 아무것도 없어야 해요.
