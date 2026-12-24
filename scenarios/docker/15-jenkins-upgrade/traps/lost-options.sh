# 설명: 옛 컨테이너의 옵션을 확인하지 않고 다시 만들면 에이전트 포트, 재시작 정책, JAVA_OPTS 가 빠진다
# 실패해야: 포트 8080, 50000
# 실패해야: 재시작 정책
# 실패해야: JAVA_OPTS
docker stop jenkins
mkdir -p ~/backup
docker run --rm -v jenkins_home:/var/jenkins_home:ro -v ~/backup:/backup busybox tar czf /backup/jenkins_home.tar.gz -C /var/jenkins_home .
docker rm jenkins
docker run -d --name jenkins -p 8080:8080 -v jenkins_home:/var/jenkins_home jenkins/jenkins:2.492.3-lts
