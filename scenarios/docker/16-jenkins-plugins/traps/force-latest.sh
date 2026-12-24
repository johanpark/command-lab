# 설명: 본체 버전 검사를 우회해 최신 플러그인을 넣으면 시작할 때 로드에 실패한다
# 실패해야: 모든 플러그인이 정상 로드됐다
docker exec jenkins jenkins-plugin-cli -d /var/jenkins_home/plugins --jenkins-version 2.504.1 --plugins $(awk '$1 ~ /^SECURITY-/ { print $2 }' ~/plugin-advisory.txt)
docker restart jenkins
