# 설명: apt update 없이 upgrade 하면 옛 목록만 보고 아무것도 올리지 않는다
# 실패해야: 새 커널이 설치됐다
sudo apt-mark hold docker-ce containerd.io
sudo apt-get -y full-upgrade
