# shellcheck shell=bash
# docker 환경 시나리오의 setup.sh 에서 helpers.sh 다음에 source 한다.

# 컨테이너 안의 dockerd 가 준비될 때까지 기다린다
wait_docker() {
  local i
  for i in $(seq 1 60); do
    docker info >/dev/null 2>&1 && return 0
    sleep 0.5
  done
  echo "dockerd 가 시작되지 않았어요:" >&2
  tail -n 20 /var/log/dockerd.log >&2
  return 1
}

# 인터넷 없이 쓸 수 있는 busybox:latest 이미지를 busybox-static 으로 만든다
ensure_busybox() {
  docker image inspect busybox:latest >/dev/null 2>&1 && return 0
  local r a
  r=$(mktemp -d)
  chmod 755 "$r" # mktemp 는 700 이라 그대로 넣으면 이미지의 / 가 700 이 돼서 root 가 아닌 사용자는 아무것도 못 연다
  mkdir -p "$r/bin" "$r/etc" "$r/tmp" "$r/root"
  cp "$(command -v busybox)" "$r/bin/busybox"
  for a in $("$r/bin/busybox" --list); do [ "$a" = busybox ] || ln -s busybox "$r/bin/$a"; done
  echo 'root:x:0:0:root:/root:/bin/sh' > "$r/etc/passwd"
  echo 'root:x:0:' > "$r/etc/group"
  echo '127.0.0.1 localhost' > "$r/etc/hosts"
  chmod 1777 "$r/tmp"
  tar -C "$r" -c . | docker import -c 'CMD ["sh"]' -c 'ENV PATH=/bin' - busybox:latest >/dev/null
  rm -rf "$r"
}

# build_image 태그 [폴더] < Dockerfile 내용
# 폴더를 주면 그 안의 파일을 빌드 컨텍스트로 쓴다
build_image() {
  local tag=$1 dir=${2:-}
  [ -n "$dir" ] || dir=$(mktemp -d)
  cat > "$dir/Dockerfile"
  docker build -q -t "$tag" "$dir" >/dev/null
}

# ---------- Jenkins 실습용 ----------
# 진짜 Jenkins 이미지는 수백 MB 에 인터넷이 필요해서, busybox 로 "겉모습만 같은" 가짜 Jenkins 를 만든다.
#  - 시작 로그, X-Jenkins 헤더, /api/json, /pluginManager/api/json 을 진짜처럼 흉내 낸다
#  - JENKINS_HOME(/var/jenkins_home) 은 VOLUME, uid 1000(jenkins) 으로 실행
#  - 플러그인은 $JENKINS_HOME/plugins/*.jpi, 시작할 때 한 번만 읽는다 (바꾸면 재시작해야 반영)
#  - jenkins-plugin-cli 는 이미지 안의 오프라인 업데이트 센터(/usr/share/jenkins/uc)에서 설치한다

# 업데이트 센터 목록: 이름|버전|필요한 최소 Jenkins|표시 이름
JENKINS_UC='
git|5.2.1|2.401.3|Git plugin
git|5.2.2|2.401.3|Git plugin
git|5.8.0|2.504.1|Git plugin
credentials|1337.1|2.401.3|Credentials Plugin
credentials|1337.2|2.401.3|Credentials Plugin
credentials|1415.1|2.479.1|Credentials Plugin
script-security|1369.1|2.426.3|Script Security Plugin
script-security|1369.3|2.426.3|Script Security Plugin
workflow-cps|3.8|2.440.3|Pipeline: Groovy
workflow-cps|3.9|2.440.3|Pipeline: Groovy
workflow-cps|4.1|2.504.1|Pipeline: Groovy
matrix-auth|3.2.2|2.401.3|Matrix Authorization Strategy Plugin
matrix-auth|3.2.3|2.401.3|Matrix Authorization Strategy Plugin
docker-workflow|580.1|2.426.3|Docker Pipeline
docker-workflow|580.2|2.426.3|Docker Pipeline
docker-workflow|611.1|2.504.1|Docker Pipeline
ssh-agent|376.1|2.401.3|SSH Agent Plugin
timestamper|1.26|2.401.3|Timestamper
ws-cleanup|0.46|2.401.3|Workspace Cleanup Plugin
mailer|488.1|2.401.3|Mailer Plugin
junit|1300.1|2.426.3|JUnit Plugin
pipeline-stage-view|2.34|2.401.3|Pipeline: Stage View Plugin
workflow-aggregator|600.1|2.401.3|Pipeline
ansicolor|1.0.5|2.401.3|AnsiColor
'
# 보안 권고(실습용 가상 데이터): 이름|영향받는 마지막 버전|고친 버전|ID|내용
JENKINS_WARNINGS='
git|5.2.1|5.2.2|SECURITY-9101|Arbitrary file read via crafted repository URL
credentials|1337.1|1337.2|SECURITY-9102|Credentials exposed in build log
script-security|1369.1|1369.3|SECURITY-9103|Sandbox bypass in Groovy scripts
workflow-cps|3.8|3.9|SECURITY-9104|Sandbox bypass in Pipeline scripts
docker-workflow|580.1|580.2|SECURITY-9105|Command injection in docker.image().inside
'
# 기본 설치 플러그인(문제와 상관없는 것들)
JENKINS_BASE_PLUGINS='ssh-agent:376.1 timestamper:1.26 ws-cleanup:0.46 mailer:488.1 junit:1300.1 pipeline-stage-view:2.34 workflow-aggregator:600.1 ansicolor:1.0.5'

# build_fake_jenkins 버전 태그...   예: build_fake_jenkins 2.492.3 jenkins/jenkins:2.492.3-lts jenkins/jenkins:lts
build_fake_jenkins() {
  local ver=$1; shift
  local d line n v req long
  d=$(mktemp -d)
  mkdir -p "$d/uc" "$d/ref/plugins"
  while IFS='|' read -r n v req long; do
    [ -n "$n" ] || continue
    mkdir -p "$d/uc/$n"
    printf 'Manifest-Version: 1.0\nShort-Name: %s\nLong-Name: %s\nPlugin-Version: %s\nJenkins-Version: %s\n' \
      "$n" "$long" "$v" "$req" > "$d/uc/$n/$v.jpi"
  done <<< "$JENKINS_UC"
  grep -v '^$' <<< "$JENKINS_WARNINGS" > "$d/uc/warnings"
  printf 'Fake jenkins.war for command-lab\nJenkins-Version: %s\n' "$ver" > "$d/jenkins.war"

  cat > "$d/jenkins.sh" <<'SH'
#!/bin/sh
# 실습용 가짜 Jenkins (command-lab). 진짜처럼 시작 로그를 찍고 8080 에서 HTTP 요청에 답한다.
JENKINS_HOME=${JENKINS_HOME:-/var/jenkins_home}
V=$(sed -n 's/^Jenkins-Version: //p' /usr/share/jenkins/jenkins.war)
S=/tmp/jenkins
ms=$((RANDOM % 300))
log() { l=$1; shift; ms=$(( (ms + RANDOM % 60 + 1) % 1000 )); printf '%s.%03d+0000 [id=%s]\t%s\t%s\n' "$(date -u '+%F %T')" "$ms" "$((RANDOM % 90 + 1))" "$l" "$*"; }
newer() { [ "$1" != "$2" ] && [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | tail -n 1)" = "$1" ]; }

if ! touch "$JENKINS_HOME/copy_reference_file.log" 2>/dev/null; then
  echo "touch: cannot touch '$JENKINS_HOME/copy_reference_file.log': Permission denied"
  echo "Can not write to $JENKINS_HOME/copy_reference_file.log. Wrong volume permissions?"
  exit 1
fi
# 이미지의 /usr/share/jenkins/ref 를 JENKINS_HOME 으로 복사 (이미 있는 파일은 건드리지 않는다)
(cd /usr/share/jenkins/ref && find . -type f) | while read -r f; do
  [ -e "$JENKINS_HOME/$f" ] && continue
  mkdir -p "$(dirname "$JENKINS_HOME/$f")" && cp "/usr/share/jenkins/ref/$f" "$JENKINS_HOME/$f"
  echo "$f -> copied" >> "$JENKINS_HOME/copy_reference_file.log"
done

log INFO "winstone.Logger#logInternal: Beginning extraction from war file"
log INFO "org.eclipse.jetty.server.Server#doStart: jetty-12.0.16; built: 2024-12-09T21:02:54.535Z; jvm 17.0.13+11"
log INFO "hudson.WebAppMain#contextInitialized: Jenkins home directory: $JENKINS_HOME found at: EnvVars.masterEnvVars.get(\"JENKINS_HOME\")"
log INFO "org.eclipse.jetty.server.AbstractConnector#doStart: Started ServerConnector@4b6e1c0{HTTP/1.1, (http/1.1)}{0.0.0.0:8080}"
log INFO "winstone.Logger#logInternal: Winstone Servlet Engine running: controlPort=disabled"
log INFO "jenkins.InitReactorRunner\$1#onAttained: Started initialization"

fresh=0
if [ ! -f "$JENKINS_HOME/config.xml" ]; then
  fresh=1
  mkdir -p "$JENKINS_HOME/secrets" "$JENKINS_HOME/jobs"
  printf "<?xml version='1.1' encoding='UTF-8'?>\n<hudson>\n  <version>%s</version>\n  <installStateName>NEW</installStateName>\n</hudson>\n" "$V" > "$JENKINS_HOME/config.xml"
  head -c 16 /dev/urandom | od -An -tx1 | tr -d ' \n' > "$JENKINS_HOME/secrets/initialAdminPassword"
fi
last=$(cat "$JENKINS_HOME/jenkins.install.InstallUtil.lastExecVersion" 2>/dev/null)
if [ -n "$last" ] && [ "$last" != "$V" ]; then
  if newer "$last" "$V"; then
    log WARNING "jenkins.install.InstallUtil#getInstallState: Jenkins was downgraded from $last to $V. Downgrades are not supported and data may be lost."
  else
    log INFO "jenkins.install.InstallUtil#getInstallState: Upgrading Jenkins. The last running version was $last. This Jenkins is version $V."
  fi
fi
echo "$V" > "$JENKINS_HOME/jenkins.install.InstallUtil.lastExecVersion"

mkdir -p "$S"
echo "$V" > "$S/version"
plist=""
for f in "$JENKINS_HOME"/plugins/*.jpi "$JENKINS_HOME"/plugins/*.hpi; do
  [ -f "$f" ] || continue
  n=$(sed -n 's/^Short-Name: //p' "$f"); v=$(sed -n 's/^Plugin-Version: //p' "$f")
  long=$(sed -n 's/^Long-Name: //p' "$f"); req=$(sed -n 's/^Jenkins-Version: //p' "$f")
  [ -n "$n" ] || { log SEVERE "hudson.PluginManager#loadDetachedPlugins: Failed to read plugin $f: not a valid plugin archive"; continue; }
  active=true
  if newer "$req" "$V"; then
    active=false
    log SEVERE "jenkins.InitReactorRunner\$1#onTaskFailed: Failed Loading plugin $long v$v ($n)
java.io.IOException: Failed to load: $long ($n $v)
 - Jenkins ($req) or higher required
	at hudson.PluginWrapper.resolvePluginDependencies(PluginWrapper.java:1015)"
  fi
  best=$(ls /usr/share/jenkins/uc/"$n" 2>/dev/null | sed 's/\.jpi$//' | while read -r u; do
    r=$(sed -n 's/^Jenkins-Version: //p' "/usr/share/jenkins/uc/$n/$u.jpi"); newer "$r" "$V" || echo "$u"; done | sort -V | tail -n 1)
  upd=false; [ -n "$best" ] && newer "$best" "$v" && upd=true
  plist="$plist${plist:+,}{\"active\":$active,\"enabled\":true,\"hasUpdate\":$upd,\"longName\":\"$long\",\"shortName\":\"$n\",\"version\":\"$v\",\"requiredCoreVersion\":\"$req\"}"
done
printf '{"_class":"hudson.LocalPluginManager","plugins":[%s]}' "$plist" > "$S/plugins.json"
log INFO "jenkins.InitReactorRunner\$1#onAttained: Listed all plugins"
log INFO "jenkins.InitReactorRunner\$1#onAttained: Started all plugins"
log INFO "jenkins.InitReactorRunner\$1#onAttained: System config loaded"
jlist=""
for c in "$JENKINS_HOME"/jobs/*/config.xml; do
  [ -f "$c" ] || continue
  j=$(basename "$(dirname "$c")")
  cls=hudson.model.FreeStyleProject; grep -q '<flow-definition' "$c" && cls=org.jenkinsci.plugins.workflow.job.WorkflowJob
  jlist="$jlist${jlist:+,}{\"_class\":\"$cls\",\"name\":\"$j\",\"url\":\"http://localhost:8080/job/$j/\",\"color\":\"blue\"}"
done
printf '{"_class":"hudson.model.Hudson","mode":"NORMAL","nodeDescription":"the Jenkins controller'"'"'s built-in node","numExecutors":2,"jobs":[%s],"useSecurity":true}' "$jlist" > "$S/api.json"
log INFO "jenkins.InitReactorRunner\$1#onAttained: Loaded all jobs"
log INFO "jenkins.InitReactorRunner\$1#onAttained: Completed initialization"
if [ "$fresh" = 1 ]; then
  log INFO "jenkins.install.SetupWizard#init: "
  printf '\n*************************************************************\n*************************************************************\n*************************************************************\n\n'
  printf 'Jenkins initial setup is required. An admin user has been created and a password generated.\nPlease use the following password to proceed to installation:\n\n%s\n\n' "$(cat "$JENKINS_HOME/secrets/initialAdminPassword")"
  printf 'This may also be found at: %s/secrets/initialAdminPassword\n\n' "$JENKINS_HOME"
  printf '*************************************************************\n*************************************************************\n*************************************************************\n\n'
fi
log INFO "hudson.lifecycle.Lifecycle#onReady: Jenkins is fully up and running"

nc -ll -p 8080 -e /usr/local/bin/jenkins-http.sh &
web=$!
nc -ll -p 50000 -e /bin/true &
agent=$!
trap 'log INFO "winstone.Logger#logInternal: JVM is terminating. Shutting down Jetty"; kill $web $agent 2>/dev/null; exit 143' TERM INT
wait
SH

  cat > "$d/jenkins-http.sh" <<'SH'
#!/bin/sh
read -r method path proto
while read -r l; do l=$(printf '%s' "$l" | tr -d '\r'); [ -z "$l" ] && break; done
S=/tmp/jenkins
V=$(cat "$S/version")
status="200 OK"; ct="application/json;charset=utf-8"
case "$path" in
  /api/json*|/api/json) body=$(cat "$S/api.json") ;;
  /pluginManager/api/json*) body=$(cat "$S/plugins.json") ;;
  /|/login*|/"?"*) ct="text/html;charset=utf-8"
     body="<!DOCTYPE html><html><head><title>Dashboard [Jenkins]</title></head><body><h1>Jenkins</h1><footer>Jenkins $V</footer></body></html>" ;;
  *) status="404 Not Found"; ct="text/html;charset=utf-8"; body="<html><body><h2>HTTP ERROR 404 Not Found</h2></body></html>" ;;
esac
[ "$method" = HEAD ] && out="" || out=$body
printf 'HTTP/1.1 %s\r\nServer: Jetty(12.0.16)\r\nX-Content-Type-Options: nosniff\r\nX-Hudson: 1.395\r\nX-Jenkins: %s\r\nX-Jenkins-Session: %s\r\nContent-Type: %s\r\nContent-Length: %s\r\nConnection: close\r\n\r\n%s' \
  "$status" "$V" "$(cut -c1-8 /proc/sys/kernel/random/boot_id)" "$ct" "$(printf '%s' "$body" | wc -c)" "$out"
SH

  cat > "$d/jenkins-plugin-cli" <<'SH'
#!/bin/sh
# 실습용 jenkins-plugin-cli (command-lab). 인터넷 대신 /usr/share/jenkins/uc 의 오프라인 업데이트 센터를 쓴다.
UC=/usr/share/jenkins/uc
V=$(sed -n 's/^Jenkins-Version: //p' /usr/share/jenkins/jenkins.war)
dir=/usr/share/jenkins/ref/plugins
mode=install; reqs=""; file=""; explicit=0
newer() { [ "$1" != "$2" ] && [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | tail -n 1)" = "$1" ]; }
usage() {
  cat <<'U'
Usage: jenkins-plugin-cli [options]
  --plugins, -p              설치할 플러그인 (공백으로 구분, 이름:버전  버전 생략/latest 면 최신)
  --plugin-file, -f          플러그인 목록 파일 (한 줄에 이름:버전)
  --plugin-download-directory, -d
                             설치할 폴더 (기본: /usr/share/jenkins/ref/plugins)
  --list, -l                 설치 폴더의 플러그인 목록
  --available-updates        업데이트가 있는 플러그인 보기
  --view-security-warnings   보안 경고가 있는 플러그인 보기
  --jenkins-version          기준 Jenkins 버전 (기본: 이미지의 jenkins.war)
U
}
while [ $# -gt 0 ]; do
  case "$1" in
    -p|--plugins) shift; while [ $# -gt 0 ] && [ "${1#-}" = "$1" ]; do reqs="$reqs $1"; shift; done; explicit=1; continue ;;
    -f|--plugin-file) file=$2; explicit=1; shift ;;
    -d|--plugin-download-directory) dir=$2; shift ;;
    -l|--list) mode=list ;;
    --available-updates) mode=updates ;;
    --view-security-warnings|--view-all-security-warnings) mode=warnings ;;
    --jenkins-version) V=$2; shift ;;
    -h|--help) usage; exit 0 ;;
    --verbose) ;;
    *) echo "Unrecognized option: $1" >&2; usage >&2; exit 1 ;;
  esac
  shift
done
if [ -n "$file" ]; then
  [ -f "$file" ] || { echo "Unable to open plugin file $file" >&2; exit 1; }
  reqs="$reqs $(sed -e 's/#.*//' -e 's/[[:space:]]//g' "$file" | grep -v '^$' | tr '\n' ' ')"
fi
installed() { for f in "$1"/*.jpi; do [ -f "$f" ] && echo "$(sed -n 's/^Short-Name: //p' "$f"):$(sed -n 's/^Plugin-Version: //p' "$f")"; done; }
best() { ls "$UC/$1" 2>/dev/null | sed 's/\.jpi$//' | while read -r u; do
  r=$(sed -n 's/^Jenkins-Version: //p' "$UC/$1/$u.jpi"); newer "$r" "$V" || echo "$u"; done | sort -V | tail -n 1; }

case "$mode" in
  list)
    echo "Installed plugins:"; installed "$dir" | tr ':' ' '; echo; echo "Bundled plugins:"; exit 0 ;;
  updates|warnings)
    if [ "$explicit" = 0 ]; then
      [ -d "${JENKINS_HOME:-/var/jenkins_home}/plugins" ] && src="${JENKINS_HOME:-/var/jenkins_home}/plugins" || src=$dir
      echo "(--plugins/-f 를 안 줘서 $src 에 설치된 플러그인 기준으로 봐요)"
      reqs=$(installed "$src" | tr '\n' ' ')
    fi
    if [ "$mode" = updates ]; then
      echo "Available updates:"
      for r in $reqs; do n=${r%%:*}; v=${r#*:}; b=$(best "$n"); [ -n "$b" ] && newer "$b" "$v" && echo "$n ($v) has an available update: $b"; done
    else
      echo "Security warnings:"
      for r in $reqs; do n=${r%%:*}; v=${r#*:}
        grep "^$n|" "$UC/warnings" | while IFS='|' read -r wn last fixed id title; do
          newer "$v" "$last" || echo "$n ($v) - $id: $title (affected: $last and earlier, fixed in $fixed)"; done
      done
    fi
    exit 0 ;;
esac

[ -n "$(echo $reqs)" ] || { echo "No plugins requested. Use --plugins or --plugin-file" >&2; exit 1; }
plan=""
for r in $reqs; do
  n=${r%%:*}; v=${r#*:}; [ "$n" = "$r" ] && v=latest
  [ -d "$UC/$n" ] || { echo "Unable to find plugin $n in update center" >&2; exit 1; }
  if [ "$v" = latest ]; then
    v=$(ls "$UC/$n" | sed 's/\.jpi$//' | sort -V | tail -n 1)
  fi
  [ -f "$UC/$n/$v.jpi" ] || { echo "Unable to find plugin $n:$v in update center (있는 버전: $(ls "$UC/$n" | sed 's/\.jpi$//' | sort -V | tr '\n' ' '))" >&2; exit 1; }
  req=$(sed -n 's/^Jenkins-Version: //p' "$UC/$n/$v.jpi")
  if newer "$req" "$V"; then
    echo "Plugin $n:$v requires a greater version of Jenkins ($req) than $V" >&2; exit 1
  fi
  plan="$plan $n:$v"
done
mkdir -p "$dir" || exit 1
echo "Plugin download location: $dir"
for p in $plan; do
  n=${p%%:*}; v=${p#*:}
  cp "$UC/$n/$v.jpi" "$dir/$n.jpi" || { echo "Unable to write $dir/$n.jpi" >&2; exit 1; }
  echo "Downloaded $n:$v"
done
echo "Done"
SH

  cat > "$d/Dockerfile" <<DOCKERFILE
FROM busybox
COPY jenkins.war /usr/share/jenkins/jenkins.war
COPY uc /usr/share/jenkins/uc
COPY ref /usr/share/jenkins/ref
COPY jenkins.sh jenkins-http.sh jenkins-plugin-cli /usr/local/bin/
RUN chmod 755 /usr/local/bin/* \
 && echo 'jenkins:x:1000:1000:jenkins:/var/jenkins_home:/bin/sh' >> /etc/passwd \
 && echo 'jenkins:x:1000:' >> /etc/group \
 && mkdir -p /var/jenkins_home \
 && chown -R 1000:1000 /var/jenkins_home /usr/share/jenkins/ref
ENV PATH=/usr/local/bin:/bin JENKINS_HOME=/var/jenkins_home JENKINS_VERSION=$ver JAVA_OPTS="" TZ=UTC
LABEL org.opencontainers.image.title="Jenkins (command-lab 실습용 가짜)" org.opencontainers.image.version="$ver"
USER jenkins
WORKDIR /var/jenkins_home
EXPOSE 8080 50000
VOLUME /var/jenkins_home
ENTRYPOINT ["/usr/local/bin/jenkins.sh"]
DOCKERFILE
  docker build -q -t "$1" "$d" >/dev/null || return 1
  local t
  for t in "${@:2}"; do docker tag "$1" "$t"; done
  rm -rf "$d"
}

# seed_jenkins_home 볼륨|절대경로 이미지 "잡1 잡2 ..." "플러그인:버전 ..."
# 운영하던 Jenkins 처럼 config.xml, 잡, 빌드 기록, 플러그인, 비밀키를 채운다
seed_jenkins_home() {
  docker run --rm -u 1000:1000 -v "$1:/var/jenkins_home" --entrypoint sh "$2" -c '
H=/var/jenkins_home
V=$(sed -n "s/^Jenkins-Version: //p" /usr/share/jenkins/jenkins.war)
mkdir -p $H/jobs $H/plugins $H/secrets $H/users/admin_1 $H/nodes $H/logs
cat > $H/config.xml <<X
<?xml version="1.1" encoding="UTF-8"?>
<hudson>
  <version>$V</version>
  <installStateName>RUNNING</installStateName>
  <numExecutors>2</numExecutors>
  <mode>NORMAL</mode>
  <useSecurity>true</useSecurity>
  <authorizationStrategy class="hudson.security.FullControlOnceLoggedInAuthorizationStrategy"/>
  <securityRealm class="hudson.security.HudsonPrivateSecurityRealm"/>
</hudson>
X
i=0
for j in $1; do
  i=$((i + 1)); mkdir -p $H/jobs/$j/builds
  if [ $((i % 2)) = 1 ]; then
    printf "<?xml version=\"1.1\" encoding=\"UTF-8\"?>\n<flow-definition plugin=\"workflow-job\">\n  <description>%s</description>\n  <definition class=\"org.jenkinsci.plugins.workflow.cps.CpsScmFlowDefinition\" plugin=\"workflow-cps\">\n    <scriptPath>Jenkinsfile</scriptPath>\n  </definition>\n</flow-definition>\n" "$j" > $H/jobs/$j/config.xml
  else
    printf "<?xml version=\"1.1\" encoding=\"UTF-8\"?>\n<project>\n  <description>%s</description>\n  <builders>\n    <hudson.tasks.Shell><command>./gradlew build</command></hudson.tasks.Shell>\n  </builders>\n</project>\n" "$j" > $H/jobs/$j/config.xml
  fi
  n=$(( (i * 37) % 200 + 12 )); echo $((n + 1)) > $H/jobs/$j/nextBuildNumber
  for b in $(seq $((n - 2)) $n); do mkdir -p $H/jobs/$j/builds/$b; echo "Finished: SUCCESS" > $H/jobs/$j/builds/$b/log; done
done
for p in $2; do n=${p%%:*}; v=${p#*:}; cp /usr/share/jenkins/uc/$n/$v.jpi $H/plugins/$n.jpi || exit 1; done
head -c 32 /dev/urandom | od -An -tx1 | tr -d " \n" > $H/secrets/master.key
printf "<?xml version=\"1.1\" encoding=\"UTF-8\"?>\n<com.cloudbees.plugins.credentials.SystemCredentialsProvider/>\n" > $H/credentials.xml
printf "<?xml version=\"1.1\" encoding=\"UTF-8\"?>\n<user><fullName>admin</fullName></user>\n" > $H/users/admin_1/config.xml
echo "$V" > $H/jenkins.install.InstallUtil.lastExecVersion
echo "$V" > $H/jenkins.install.UpgradeWizard.state
' seed "$3" "$4"
}

# jenkins 컨테이너가 8080 에 답할 때까지 기다린다: wait_jenkins [포트]
wait_jenkins() {
  local i
  for i in $(seq 1 40); do
    curl -fsS -o /dev/null "http://127.0.0.1:${1:-8080}/login" 2>/dev/null && return 0
    sleep 0.25
  done
  return 1
}
