# 설명: nofail 이 없으면 디스크를 못 찾을 때 서버가 부팅 도중 멈춘다
# 실패해야: nofail
uuid=$(sudo blkid -t LABEL=jenkins-data -s UUID -o value)
echo "UUID=$uuid /data ext4 defaults 0 2" | sudo tee -a /etc/fstab
sudo mount -a
docker update --restart unless-stopped jenkins
docker start jenkins
