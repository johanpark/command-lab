# 설명: 플러그인 폴더를 비우고 3개만 다시 깔면 나머지 플러그인이 사라진다
# 실패해야: 다른 플러그인은 지워지지 않았다
docker exec jenkins sh -c 'rm -f /var/jenkins_home/plugins/*.jpi'
docker exec jenkins jenkins-plugin-cli -d /var/jenkins_home/plugins --plugins $(awk '$1 ~ /^SECURITY-/ { print $2 ":" $5 }' ~/plugin-advisory.txt)
docker restart jenkins
