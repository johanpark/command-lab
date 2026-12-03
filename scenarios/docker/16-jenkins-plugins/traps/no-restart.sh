# 설명: 파일만 바꾸고 재시작하지 않으면 Jenkins 는 여전히 취약한 옛 버전을 쓴다
# 실패해야: 이상으로 올라가 실행 중이다
docker exec jenkins jenkins-plugin-cli -d /var/jenkins_home/plugins --plugins $(awk '$1 ~ /^SECURITY-/ { print $2 ":" $5 }' ~/plugin-advisory.txt)
