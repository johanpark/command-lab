# 설명: Jenkins 를 먼저 띄우고 나중에 디스크를 붙이면 컨테이너는 여전히 빈 폴더를 본다
# 실패해야: 기존 잡
sudo mkdir -p /data/jenkins_home
sudo chown 1000:1000 /data/jenkins_home
docker update --restart unless-stopped jenkins
docker start jenkins
uuid=$(sudo blkid -t LABEL=jenkins-data -s UUID -o value)
echo "UUID=$uuid /data ext4 defaults,nofail 0 2" | sudo tee -a /etc/fstab
sudo mount -a
