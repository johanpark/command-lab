# 설명: mount 와 docker start 만 하면 지금은 되지만 다음 재부팅에 똑같이 깨진다
# 실패해야: /etc/fstab
# 실패해야: 재시작 정책
dev=$(sudo blkid -t LABEL=jenkins-data -o device)
sudo mount "$dev" /data
docker start jenkins
