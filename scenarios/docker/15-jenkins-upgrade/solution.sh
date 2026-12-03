docker inspect jenkins --format '{{json .Config.Env}} {{json .HostConfig.PortBindings}} {{.HostConfig.RestartPolicy.Name}}'
opts=$(docker inspect jenkins --format '{{range .Config.Env}}{{println .}}{{end}}' | sed -n 's/^JAVA_OPTS=//p')
docker stop jenkins
mkdir -p ~/backup
docker run --rm -v jenkins_home:/var/jenkins_home:ro -v ~/backup:/backup busybox \
  tar czf /backup/jenkins_home-$(date +%F).tar.gz -C /var/jenkins_home .
tar tzf ~/backup/jenkins_home-*.tar.gz | head
docker rm jenkins
docker run -d --name jenkins -p 8080:8080 -p 50000:50000 -v jenkins_home:/var/jenkins_home \
  --restart unless-stopped -e JAVA_OPTS="$opts" -e TZ=Asia/Seoul jenkins/jenkins:2.492.3-lts
