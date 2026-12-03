# 설명: latest 는 LTS 가 아니라 weekly 버전이다
# 실패해야: jenkins/jenkins:2.492.3-lts 이미지다
docker stop jenkins
mkdir -p ~/backup
docker run --rm -v jenkins_home:/var/jenkins_home:ro -v ~/backup:/backup busybox tar czf /backup/jenkins_home.tar.gz -C /var/jenkins_home .
opts=$(docker inspect jenkins --format '{{range .Config.Env}}{{println .}}{{end}}' | sed -n 's/^JAVA_OPTS=//p')
docker rm jenkins
docker run -d --name jenkins -p 8080:8080 -p 50000:50000 -v jenkins_home:/var/jenkins_home --restart unless-stopped -e JAVA_OPTS="$opts" -e TZ=Asia/Seoul jenkins/jenkins:latest
