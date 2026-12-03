# 설명: hold 없이 전부 올리면 docker-ce 가 올라가면서 Docker 데몬이 재시작된다
# 실패해야: docker-ce 가 hold
# 실패해야: 원래 버전 그대로
sudo apt-get update
sudo apt-get -y full-upgrade
sed -n 's/^linux-image-//p' /var/run/reboot-required.pkgs > ~/answer.txt
