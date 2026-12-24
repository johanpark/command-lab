# 설명: apt-get upgrade 는 새 패키지가 필요한 커널 메타 패키지를 kept back 한다
# 실패해야: 새 커널이 설치됐다
sudo apt-get update
sudo apt-mark hold docker-ce containerd.io
sudo apt-get -y upgrade
