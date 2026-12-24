# 설명: 디스크를 붙이지 않고 빈 폴더로 Jenkins 를 띄우면 초기 설정 상태가 된다
# 실패해야: 데이터 디스크(jenkins-data)가 /data 에 붙어 있다
# 실패해야: 기존 잡
sudo mkdir -p /data/jenkins_home
sudo chown 1000:1000 /data/jenkins_home
docker update --restart unless-stopped jenkins
docker start jenkins
