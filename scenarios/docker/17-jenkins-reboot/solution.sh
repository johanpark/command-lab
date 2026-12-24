docker ps -a
docker inspect jenkins --format '{{.HostConfig.RestartPolicy.Name}} {{json .Mounts}}'
df -h /data
sudo blkid
uuid=$(sudo blkid -t LABEL=jenkins-data -s UUID -o value)
echo "UUID=$uuid  /data  ext4  defaults,nofail  0  2" | sudo tee -a /etc/fstab
sudo mount -a
df -h /data
ls /data/jenkins_home
docker update --restart unless-stopped jenkins
docker start jenkins
