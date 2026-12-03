# 설명: fstab 에 /dev 장치 이름을 쓰면 재부팅 때 이름이 바뀌어 엉뚱한 디스크가 붙을 수 있다
# 실패해야: UUID 로 들어 있다
dev=$(sudo blkid -t LABEL=jenkins-data -o device)
echo "$dev /data ext4 defaults,nofail 0 2" | sudo tee -a /etc/fstab
sudo mount -a
docker update --restart unless-stopped jenkins
docker start jenkins
