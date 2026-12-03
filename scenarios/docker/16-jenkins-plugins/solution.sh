cat ~/plugin-advisory.txt
docker exec jenkins jenkins-plugin-cli --view-security-warnings
docker exec jenkins jenkins-plugin-cli -d /var/jenkins_home/plugins \
  --plugins $(awk '$1 ~ /^SECURITY-/ { print $2 ":" $5 }' ~/plugin-advisory.txt)
docker restart jenkins
