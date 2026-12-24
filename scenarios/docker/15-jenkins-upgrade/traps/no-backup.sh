# 설명: 백업 없이 바로 교체하면 업그레이드가 잘못됐을 때 되돌릴 방법이 없다
# 실패해야: 백업
opts=$(docker inspect jenkins --format '{{range .Config.Env}}{{println .}}{{end}}' | sed -n 's/^JAVA_OPTS=//p')
docker rm -f jenkins
docker run -d --name jenkins -p 8080:8080 -p 50000:50000 -v jenkins_home:/var/jenkins_home --restart unless-stopped -e JAVA_OPTS="$opts" -e TZ=Asia/Seoul jenkins/jenkins:2.492.3-lts
