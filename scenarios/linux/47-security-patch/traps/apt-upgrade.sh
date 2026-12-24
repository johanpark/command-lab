# 설명: apt(=apt-get 아님) upgrade 는 새 패키지 설치를 허용해서 커널도 올라간다
# 통과해야
sudo apt update
sudo apt-mark hold docker-ce containerd.io
sudo apt -y upgrade
sed -n 's/^linux-image-//p' /var/run/reboot-required.pkgs > ~/answer.txt
