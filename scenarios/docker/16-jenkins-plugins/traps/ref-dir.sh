# 설명: -d 없이 기본 폴더(ref)에 설치하면 이미 있는 플러그인은 바뀌지 않는다
# 실패해야: 이상으로 올라가 실행 중이다
docker exec jenkins jenkins-plugin-cli --plugins $(awk '$1 ~ /^SECURITY-/ { print $2 ":" $5 }' ~/plugin-advisory.txt)
docker restart jenkins
