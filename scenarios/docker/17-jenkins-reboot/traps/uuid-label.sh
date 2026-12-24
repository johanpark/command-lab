# 설명: LABEL= 로 적어도 파일 시스템에 새겨진 이름이라 재부팅에 안전하다
# 통과해야
echo "LABEL=jenkins-data /data ext4 defaults,nofail 0 2" | sudo tee -a /etc/fstab
sudo mount -a
docker update --restart always jenkins
docker start jenkins
