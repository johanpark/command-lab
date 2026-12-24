`docker ps -a` 로 jenkins 가 언제, 어떻게 꺼졌는지 보고, `docker inspect jenkins --format '{{.HostConfig.RestartPolicy.Name}}'` 로 재시작 정책을 보세요. `node-exporter` 는 왜 다시 떴을까요?
---
`docker start jenkins` 를 해 보면 금방 다시 꺼지고, `docker logs jenkins` 에 `Wrong volume permissions?` 가 보여요. Docker 가 없는 폴더 `/data/jenkins_home` 을 root 소유로 **새로 만들었기** 때문이에요. 여기서 `chown` 으로 권한을 고치면 Jenkins 가 빈 폴더로 떠 버리니 멈추고, `df -h /data` 를 보세요. `/data` 는 지금 **루트 디스크의 빈 폴더**예요. 손으로 `mount` 한 건 재부팅하면 풀립니다.
---
`lsblk` 와 `sudo blkid` 로 `LABEL="jenkins-data"` 인 디스크를 찾으세요. `sudo mount /dev/loopN /data` → `ls /data/jenkins_home` 로 데이터가 보이는지 확인.
---
fstab 한 줄: `UUID=<blkid 의 UUID>  /data  ext4  defaults,nofail  0  2`
`echo "UUID=... /data ext4 defaults,nofail 0 2" | sudo tee -a /etc/fstab` (`>>` 는 sudo 가 안 먹으니 `tee -a`).
검증: `sudo findmnt --verify`, 그리고 `sudo umount /data && sudo mount -a && df -h /data` 로 fstab 만으로 붙는지 확인.
---
마지막으로 `docker update --restart unless-stopped jenkins` → `docker start jenkins` → `curl -s localhost:8080/api/json | jq -r '.jobs[].name'`.
