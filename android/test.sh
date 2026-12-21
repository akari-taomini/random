#!/usr/bin/env bash
set -euo pipefail
script=$(realpath "$(dirname "$0")/tao.sh")
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
export HOME="$root/home test" PREFIX="$root/com.termux/files/usr"
b="$PREFIX/bin"
mkdir -p "$HOME" "$b"
ln -s "$(command -v bash)" "$b/bash"
export real_git=$(command -v git) real_npm=$(command -v npm) real_node=$(command -v node)
export PATH="$b:$PATH" GIT_CONFIG_NOSYSTEM=1 NPM_CONFIG_OFFLINE=true
export source_repo="$root/source" url=https://github.com/SillyTavern/SillyTavern.git
git init -q -b release "$source_repo"
cd "$source_repo"
mkdir express
echo '{"name":"express","version":"1.0.0"}' > express/package.json
echo '{"name":"fake-st","version":"1.0.0","dependencies":{"express":"file:express"}}' > package.json
cat > server.js <<'JS'
const fs=require('node:fs')
fs.appendFileSync(process.env.HOME+'/flags',JSON.stringify(process.execArgv)+'\n')
fs.appendFileSync(process.env.HOME+'/started',process.argv.slice(2).join(' ')+'\n')
if(process.env.HOLD) setTimeout(()=>{},30000)
if(process.env.GUIDE) require('node:http').createServer((q,r)=>r.end('local fixture')).listen(8000,'127.0.0.1')
JS
commit_fixture() { git add . && git -c user.name=Test -c user.email=test@example.com commit -qm fixture; }
commit_fixture
cat > "$b/pkg" <<'EOF'
#!/bin/bash
echo "$*" >> "$HOME/pkg"
if [[ $1 == upgrade ]]; then
  test -z "${FAIL_UPGRADE:-}" || exit 33
  touch "$HOME/updated"
  rm -f "$HOME/oldssl"
elif [[ $1 == install ]]; then
  test -f "$HOME/updated" || exit 34
  touch "$HOME/ready"
  ln -sf /bin/true "$PREFIX/bin/esbuild"
else
  exit 35
fi
EOF
cat > "$b/node" <<'EOF'
#!/bin/bash
test -f "$HOME/ready" || exit 127
if [[ -e "$HOME/oldssl" || -n ${BROKEN_SSL:-} ]]; then
  echo 'CANNOT LINK EXECUTABLE "node": library "libcrypto.so.4" not found' >&2
  exit 1
fi
exec "$real_node" "$@"
EOF
cat > "$b/git" <<'EOF'
#!/bin/bash
test -f "$HOME/ready" || exit 127
if [[ $* == *clone* ]]; then
  echo clone >> "$HOME/clones"
  [[ -z ${FAIL_CLONE:-} ]] || exit 42
  [[ -z ${HTTP1:-} || $* == *HTTP/1.1* ]] || exit 41
fi
if [[ $* != *clone* && $1 != fetch ]]; then exec "$real_git" "$@"; fi
exec "$real_git" -c "url.file://$source_repo.insteadOf=$url" "$@"
EOF
cat > "$b/npm" <<'EOF'
#!/bin/bash
test -f "$HOME/ready" || exit 127
if [[ $1 == install ]]; then
  echo npm >> "$HOME/installs"
  test -z "${FAIL_NPM:-}" || exit 41
fi
exec "$real_npm" "$@"
EOF
cat > "$b/dpkg-query" <<'EOF'
#!/bin/bash
exit 1
EOF
cat > "$b/dpkg" <<'EOF'
#!/bin/bash
echo arm
EOF
chmod +x "$b"/{pkg,git,npm,node,dpkg,dpkg-query}
export app="$HOME/SillyTavern"
reject() { if "$@" > "$root/log" 2>&1; then echo "Unexpected success $*"; cat "$root/log"; exit 1; fi; grep -F "$expected" "$root/log"; }
mkdir "$app"; touch "$app/keep"
expected=已保留 reject bash "$script"
test -f "$app/keep" && test ! -e "$b/启动" || exit 1
mv "$app" "$HOME/old"
echo test > "$b/启动"
expected=同名 reject bash "$script"
grep test "$b/启动"; rm "$b/启动"
echo other > "$b/更新"
expected=同名 reject bash "$script"
grep other "$b/更新"; rm "$b/更新"
[[ ! -e "$b/启动" ]]
echo other > "$b/扩容"
expected=同名 reject bash "$script"
grep other "$b/扩容"; rm "$b/扩容"
expected=升级失败 reject env FAIL_UPGRADE=1 bash "$script"
[[ ! -e "$HOME/ready" && ! -e "$HOME/clones" ]]
expected=libcrypto.so.4 reject env BROKEN_SSL=1 启动
grep -F 'Node.js 无法运行' "$root/log"
[[ ! -e "$HOME/clones" ]]
touch "$HOME/oldssl"
expected=下载失败 reject env FAIL_CLONE=1 启动
[[ ! -e "$HOME/oldssl" ]]
grep -q '^upgrade -y --no-remove -o Dpkg::Options::=--force-confold' "$HOME/pkg"
grep -q '^install .* openssl git nodejs-lts npm esbuild' "$HOME/pkg"
test ! -e "$app" && test -x "$b/启动" || exit 1
[[ ! -e "$b/tao" && -x "$b/更新" && -x "$b/修复" ]]
启动 帮助 | grep '更新'
cat "$HOME/pkg"
grep -q 'git nodejs-lts npm esbuild' "$HOME/pkg"
expected=依赖安装失败 reject env HTTP1=1 FAIL_NPM=1 启动
test -e "$app/.git/tao-st" && test ! -e "$HOME/started" || exit 1
启动
grep -q -- '--listen=false --port=8000 --browserLaunchEnabled=true --browserLaunchHostname=127.0.0.1' "$HOME/started"
mkdir "$app/data"; echo keep > "$app/data/myfile"
echo test > "$app/config.yaml"
# Simulate a user who installed before the command rename.
mv "$b/启动" "$b/tao"
rm "$b/更新" "$b/修复" "$b/扩容"
before=$(wc -l < "$HOME/pkg")
FAIL_NPM=1 FAIL_UPGRADE=1 bash "$script"
[[ $(wc -l < "$HOME/pkg") == "$before" ]]
[[ -x "$b/tao" && -x "$b/启动" && -x "$b/更新" && -x "$b/修复" ]]
grep keep "$app/data/myfile"
grep test "$app/config.yaml"
[[ $(wc -l < "$HOME/installs") == 2 ]]
test -x "$b/扩容"
mem="$app/.git/tao-memory-mib"
printf '1\nn\n' | 扩容
[[ ! -e $mem ]]
printf '8\n' | expected=设置未变 reject 扩容
printf '1\ny\n' | 扩容
grep -qx '2048' "$mem"
git -C "$app" diff --exit-code
touch "$HOME/oldssl"
修复
tail -1 "$HOME/flags" | grep -Fq -- '--max-old-space-size=2048'
[[ ! -e "$HOME/oldssl" ]]
[[ $(wc -l < "$HOME/pkg") == $((before+1)) ]]
[[ $(wc -l < "$HOME/installs") == 3 ]]
echo hello > version; commit_fixture
更新
tail -1 "$HOME/flags" | grep -Fq -- '--max-old-space-size=2048'
grep hello "$app/version"
grep keep "$app/data/myfile"
grep test "$app/config.yaml"
echo changed > "$app/version"
expected=本地修改 reject 更新
grep changed "$app/version"
HOLD=1 启动 > "$root/holding" 2>&1 &
pid=$!
for n in {1..100}; do
  [[ $(wc -l < "$HOME/started") == 5 ]] && break
  sleep .1
done
[[ $(wc -l < "$HOME/started") == 5 ]]
expected=正在运行 reject 启动
expected=Ctrl+C reject 扩容
tail -1 "$HOME/flags" | grep -Fq -- '--max-old-space-size=2048'
kill "$pid"; wait "$pid" || :
"$real_node" -e 'require("net").createServer().listen(8000,"127.0.0.1",()=>console.log("up"))' > "$root/port" &
pid=$!
for n in {1..30}; do grep -q up "$root/port" && break; sleep .1; done
expected='端口 8000' reject 启动
kill "$pid"; wait "$pid" || :
printf '0\ny\n' | 扩容
[[ ! -e $mem ]]
# Simulate Android browser handoff and MT launching. No real app or storage grant.
cat > "$b/termux-open-url" <<'EOF'
#!/bin/bash
echo "$1" > "$HOME/guide-url"
EOF
cat > "$b/am" <<'EOF'
#!/bin/bash
echo "$*" >> "$HOME/am-log"
[[ ! -f "$HOME/no-mt" ]] || exit 1
EOF
chmod +x "$b"/{am,termux-open-url}
start_guide(){
  rm -f "$HOME/guide-url"
  GUIDE=1 启动 "$@" > "$root/guide-log" 2>&1 &
  pid=$!
  for n in {1..150}; do [[ -s "$HOME/guide-url" ]] && break; sleep .1; done
  [[ -s "$HOME/guide-url" ]] || { cat "$root/guide-log"; kill "$pid" || :; exit 1; }
  url=$(cat "$HOME/guide-url")
  [[ $url == http://127.0.0.1:*/* ]]
  origin=${url%/*}
}
stop_guide(){ kill "$pid"; wait "$pid" || :; }
# The previous guide should not hide the new download link on upgrade.
touch "$app/.git/mt-guide-seen"
start_guide
curl -fsS "$url" > "$root/page"
tail -1 "$HOME/flags" | grep -Fxq '[]'
grep -q '打开 MT 管理器'  "$root/page"
grep -Fq 'href="https://mt.cc/download/" target="_blank" rel="noopener noreferrer"' "$root/page"
grep -Fq 'href="http://127.0.0.1:8000/" id="go"' "$root/page"
grep -Fq '怎么备份 data 和换机恢复' "$root/page"
grep -Fq 'SillyTavern/data/default-user' "$root/page"
grep -Fq 'API 密钥' "$root/page"
grep -Fq '不会自动备份' "$root/page"
[[ -f "$app/.git/mt-guide-v2-seen" ]]
[[ $(curl -s -w '%{http_code}' -o /dev/null -X POST "$url/mt") == 403 ]]
[[ ! -e "$HOME/am-log" ]]
post(){ curl -s -w '%{http_code}' -o /dev/null -H "Origin: $origin" -H 'X-Guide: 1' -X POST "$url/$1"; }
[[ $(post mt) == 204 ]]
grep -q 'android.intent.category.LAUNCHER -p bin.mt.plus' "$HOME/am-log"
touch "$HOME/no-mt"
[[ $(post mt) == 503 ]]
[[ $(post done) == 204 ]]
sleep .5
if curl -fsS --max-time 1 "$url" >/dev/null 2>&1; then exit 1; fi
curl -fsS http://127.0.0.1:8000/ | grep -q fixture
stop_guide
启动
tail -1 "$HOME/started" | grep -q 'browserLaunchEnabled=true'
start_guide 引导
curl -fsS "$url" > "$root/page"
stop_guide
mv "$app" "$HOME/moved"
ln -s "$HOME/moved" "$app"
expected=已保留 reject 启动
printf 'Fixture tests passed\n'
