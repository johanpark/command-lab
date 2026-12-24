# 설명: -v 를 빼먹으면 이름 없는 새 볼륨이 붙어서 잡이 사라진 것처럼 보인다
# 실패해야: 기존 jenkins_home 볼륨이 연결
# 실패해야: 기존 잡
docker stop jenkins
mkdir -p ~/backup
docker run --rm -v jenkins_home:/var/jenkins_home:ro -v ~/backup:/backup busybox tar czf /backup/jenkins_home.tar.gz -C /var/jenkins_home .
opts=$(docker inspect jenkins --format '{{range .Config.Env}}{{println .}}{{end}}' | sed -n 's/^JAVA_OPTS=//p')
docker rm jenkins
docker run -d --name jenkins -p 8080:8080 -p 50000:50000 --restart unless-stopped -e JAVA_OPTS="$opts" -e TZ=Asia/Seoul jenkins/jenkins:2.492.3-lts
