cat ~/patch-notice.txt
sudo apt-get update
apt list --upgradable
sudo apt-mark hold docker-ce containerd.io
sudo apt-get -y full-upgrade
apt-mark showhold
cat /var/run/reboot-required.pkgs
sed -n 's/^linux-image-//p' /var/run/reboot-required.pkgs > ~/answer.txt
