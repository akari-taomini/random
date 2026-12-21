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
fs.appendFileSync(process.env.HOME+'/started',process.argv.slice(2).join(' ')+'\n')
if(process.env.HOLD) setTimeout(()=>{},30000)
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
test -f "$app/keep" && test ! -e "$b/tao" || exit 1
mv "$app" "$HOME/old"
echo test > "$b/tao"
expected=同名 reject bash "$script"
grep test "$b/tao"; rm "$b/tao"
expected=升级失败 reject env FAIL_UPGRADE=1 bash "$script"
[[ ! -e "$HOME/ready" && ! -e "$HOME/clones" ]]
expected=libcrypto.so.4 reject env BROKEN_SSL=1 tao
grep -F 'Node.js 无法运行' "$root/log"
[[ ! -e "$HOME/clones" ]]
touch "$HOME/oldssl"
expected=下载失败 reject env FAIL_CLONE=1 tao
[[ ! -e "$HOME/oldssl" ]]
grep -q '^upgrade -y --no-remove -o Dpkg::Options::=--force-confold' "$HOME/pkg"
grep -q '^install .* openssl git nodejs-lts npm esbuild' "$HOME/pkg"
test ! -e "$app" && test -x "$b/tao" || exit 1
cat "$HOME/pkg"
grep -q 'git nodejs-lts npm esbuild' "$HOME/pkg"
expected=依赖安装失败 reject env HTTP1=1 FAIL_NPM=1 tao
test -e "$app/.git/tao-st" && test ! -e "$HOME/started" || exit 1
tao
grep -q -- '--listen=false --port=8000 --browserLaunchEnabled=true --browserLaunchHostname=127.0.0.1' "$HOME/started"
mkdir "$app/data"; echo keep > "$app/data/myfile"
echo test > "$app/config.yaml"
before=$(wc -l < "$HOME/pkg")
FAIL_NPM=1 FAIL_UPGRADE=1 bash "$script"
[[ $(wc -l < "$HOME/pkg") == "$before" ]]
[[ $(wc -l < "$HOME/installs") == 2 ]]
touch "$HOME/oldssl"
tao repair
[[ ! -e "$HOME/oldssl" ]]
[[ $(wc -l < "$HOME/pkg") == $((before+1)) ]]
[[ $(wc -l < "$HOME/installs") == 3 ]]
echo hello > version; commit_fixture
tao update
grep hello "$app/version"
grep keep "$app/data/myfile"
grep test "$app/config.yaml"
echo changed > "$app/version"
expected=本地修改 reject tao update
grep changed "$app/version"
HOLD=1 tao > "$root/holding" 2>&1 &
pid=$!
for n in {1..100}; do
  [[ $(wc -l < "$HOME/started") == 5 ]] && break
  sleep .1
done
[[ $(wc -l < "$HOME/started") == 5 ]]
expected=正在运行 reject tao
kill "$pid"; wait "$pid" || :
"$real_node" -e 'require("net").createServer().listen(8000,"127.0.0.1",()=>console.log("up"))' > "$root/port" &
pid=$!
for n in {1..30}; do grep -q up "$root/port" && break; sleep .1; done
expected='端口 8000' reject tao
kill "$pid"; wait "$pid" || :
mv "$app" "$HOME/moved"
ln -s "$HOME/moved" "$app"
expected=已保留 reject tao
printf 'Fixture tests passed\n'
