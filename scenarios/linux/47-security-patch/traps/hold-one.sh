# 설명: docker-ce 만 hold 하면 containerd.io 가 올라가면서 역시 Docker 가 재시작된다
# 실패해야: containerd.io 가 hold
sudo apt-get update
sudo apt-mark hold docker-ce
sudo apt-get -y full-upgrade
sed -n 's/^linux-image-//p' /var/run/reboot-required.pkgs > ~/answer.txt
