`cat ~/security-advisory.txt` 로 올릴 버전을 확인하고, `docker images jenkins/jenkins` 로 어떤 태그가 있는지 보세요. `lts` 와 `2.492.3-lts` 는 지금은 같은 이미지지만, `lts` 는 다음 달엔 다른 버전을 가리켜요. 운영 서버는 **버전을 고정한 태그**를 씁니다. `latest` 는 LTS 가 아니라 weekly 예요.
---
컨테이너를 지우면 실행 옵션도 같이 사라져요. 지우기 **전에** `docker inspect jenkins` 로 적어 두세요.
`docker inspect jenkins --format '{{json .Config.Env}}'`, `'{{json .HostConfig.PortBindings}}'`, `'{{.HostConfig.RestartPolicy.Name}}'`, `'{{json .Mounts}}'`
---
백업은 Jenkins 를 **멈춘 뒤** 하는 게 안전해요 (쓰는 중인 파일이 깨지지 않게):
`docker stop jenkins` → `mkdir -p ~/backup` →
`docker run --rm -v jenkins_home:/var/jenkins_home:ro -v ~/backup:/backup busybox tar czf /backup/jenkins_home-$(date +%F).tar.gz -C /var/jenkins_home .`
→ `tar tzf ~/backup/jenkins_home-*.tar.gz | grep -E 'config.xml|jobs/' | head`
---
`docker rm jenkins` 후, inspect 로 본 옵션을 그대로 넣어서:
`docker run -d --name jenkins -p 8080:8080 -p 50000:50000 -v jenkins_home:/var/jenkins_home --restart unless-stopped -e JAVA_OPTS="..." -e TZ=Asia/Seoul jenkins/jenkins:2.492.3-lts`
`-v jenkins_home:...` 를 빠뜨리면 빈 새 볼륨이 생겨서 **초기 설정 화면**이 떠요 (잡이 다 사라진 것처럼 보임).
---
`docker logs jenkins | grep -E 'Upgrading|fully up'` 로 업그레이드 로그를 보고, `curl -sI localhost:8080 | grep X-Jenkins`, `curl -s localhost:8080/api/json | jq -r '.jobs[].name'` 로 확인하세요.
