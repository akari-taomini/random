#!/data/data/com.termux/files/usr/bin/bash
# tao-st | 桃mini · 安卓酒馆
set -Eeuo pipefail
umask 077

say() { printf '\n🍑 %s\n' "$*"; }
fail() { printf '\n[已停止] %s\n' "$*" >&2; exit 1; }
usage() {
    printf '%s\n' 'tao         启动酒馆' 'tao update  更新官方稳定版并启动' \
        'tao repair  重新检查安装依赖并启动' 'Ctrl+C      在酒馆所在的终端停止服务'
}
case ${1:-start} in
    help|-h|--help) usage; exit 0 ;;
    start|update|repair) mode=${1:-start} ;;
    *) usage; exit 2 ;;
esac
(( $# <= 1 )) || { usage; exit 2; }
[[ ${PREFIX:-} == */com.termux/files/usr && -x "$PREFIX/bin/bash" ]] && command -v pkg >/dev/null ||
    fail '请在安卓手机的 Termux 中运行。'
[[ -d "$HOME" && "$HOME" != / ]] || fail '找不到 Termux 主目录。'
script=$(realpath -- "$0")
cd "$HOME"
repo=https://github.com/SillyTavern/SillyTavern.git
app="$HOME/SillyTavern"
launcher="$PREFIX/bin/tao"
stamp="$app/.git/tao-st"
stage=''
temp_bin=''
cleanup() {
    if [[ -n $stage ]]; then rm -rf -- "$stage"; fi
    if [[ -n $temp_bin ]]; then rm -f -- "$temp_bin"; fi
}
trap cleanup EXIT
trap 'fail "第 $LINENO 行执行失败，请查看上方报错。"' ERR
command -v flock >/dev/null || fail '请先运行 pkg install util-linux 后重试。'
exec 9>>"$HOME/.tao-st.lock"
flock -n 9 || fail '已有安装或酒馆正在运行。请打开 http://127.0.0.1:8000 或回原窗口查看。'

# Only manage a checkout that this installer created.
managed() {
    [[ -d "$app" && ! -L "$app" && -d "$app/.git" && ! -L "$app/.git" &&
       -f "$stamp" && ! -L "$stamp" && $(<"$stamp") == "$repo" ]]
}
if [[ -e "$app" || -L "$app" ]]; then
    managed || fail '发现已有 ~/SillyTavern，已保留原目录。请用原来的方式启动，无需重装。'
elif [[ $mode != start ]]; then
    fail '未找到酒馆。请先运行 tao 安装。'
fi

# Save a retryable command before the first network request.
if [[ -e "$launcher" || -L "$launcher" ]]; then
    [[ -f "$launcher" && ! -L "$launcher" ]] && grep -Fxq '# tao-st | 桃mini · 安卓酒馆' "$launcher" ||
        fail '已有同名 tao 命令，已停止以免覆盖。'
fi
if [[ ! "$script" -ef "$launcher" ]]; then
    temp_bin=$(mktemp "$PREFIX/bin/.tao.XXXXXXXX")
    { printf '#!%s/bin/bash\n' "$PREFIX"; tail -n +2 -- "$script"; } > "$temp_bin"
    chmod 700 "$temp_bin"
    mv -fT -- "$temp_bin" "$launcher"
    temp_bin=''
    say '快捷命令已就绪。下次启动或下载中断后，输入 tao 回车即可。'
fi

say '1/4  检查手机运行环境'
packages=()
git --version >/dev/null 2>&1 || packages+=(git)
node_ok() { node -e 'process.exit(Number(process.versions.node.split(".")[0]) >= 20 ? 0 : 1)' >/dev/null 2>&1; }
if ! node_ok; then
    if dpkg-query -W -f='${Status}' nodejs 2>/dev/null | grep -q 'install ok installed'; then
        packages+=(nodejs)
    else
        packages+=(nodejs-lts)
    fi
    packages+=(npm)
elif ! npm --version >/dev/null 2>&1; then
    packages+=(npm)
fi
if [[ $(dpkg --print-architecture) == arm ]] && ! command -v esbuild >/dev/null; then
    packages+=(esbuild)
fi
if (( ${#packages[@]} )); then
    export DEBIAN_FRONTEND=noninteractive
    pkg update -y && pkg install -y "${packages[@]}" ||
        fail 'Termux 软件包下载失败。检查网络，或运行 termux-change-repo 换源后再输入 tao。'
    hash -r
fi
node_ok && npm --version >/dev/null && git --version >/dev/null ||
    fail '需要可用的 Node.js 20+、npm 和 Git。检查 Termux 软件包版本后再试。'
node -e 'const s=require("net").createServer(); s.once("error",()=>process.exit(1)); s.listen(8000,"127.0.0.1",()=>s.close())' ||
    fail '无法使用端口 8000。若酒馆已启动，请在浏览器打开 http://127.0.0.1:8000 。'

say '2/4  准备 SillyTavern 官方稳定版'
export GIT_TERMINAL_PROMPT=0
if ! managed; then
    stage=$(mktemp -d "$HOME/.tao-download.XXXXXXXX")
    clone_args=(--depth 1 --single-branch --branch release "$repo")
    src="$stage/first"
    if ! git clone "${clone_args[@]}" "$src"; then
        say '首次下载失败，正在用 HTTP/1.1 重试'
        src="$stage/retry"
        git -c http.version=HTTP/1.1 clone "${clone_args[@]}" "$src" ||
            fail '下载失败。请检查 Termux 能否访问 GitHub，网络恢复后输入 tao。'
    fi
    [[ -f "$src/server.js" && -f "$src/package.json" && -d "$src/.git" ]] ||
        fail '下载的仓库不完整，请重新运行 tao。'
    printf '%s\n' "$repo" > "$src/.git/tao-st"
    mv -nT -- "$src" "$app"
    [[ ! -e "$src" ]] || fail '安装目录已被占用，未覆盖。'
    cleanup
    stage=''
fi
managed || fail '目录校验失败，已停止。'
cd "$app"
if [[ $mode == update ]]; then
    [[ $(git remote get-url origin) == "$repo" && $(git branch --show-current) == release ]] ||
        fail '仓库来源或分支已改变，请手动管理更新。'
    git diff --quiet && git diff --cached --quiet ||
        fail '有本地修改，已取消更新。保留修改并输入 tao 可继续启动。'
    git fetch --no-tags origin release && git merge --ff-only FETCH_HEAD ||
        fail '更新未完成。请检查网络及分支状态，不会强制重置。'
fi
[[ -f server.js && -f package.json ]] || fail '缺少酒馆程序文件，请先备份 data 和 config.yaml，再检查仓库。'

say '3/4  检查酒馆依赖'
export NODE_ENV=production
# Match upstream start.sh. Skip npm on ordinary launches, including offline ones.
signature=$( { node -v; sha256sum package.json; if [[ -f package-lock.json ]]; then sha256sum package-lock.json; fi; } | sha256sum)
deps=.git/tao-deps
if [[ $mode == repair || ! -d node_modules/express || ! -f $deps || $(<"$deps") != "$signature" ]]; then
    rm -f -- "$deps"
    say '正在安装依赖，首次可能需要几分钟，请留在 Termux'
    npm install --no-save --no-audit --no-fund --loglevel=error --no-progress --omit=dev --ignore-scripts ||
        fail '依赖安装失败。请检查 npm 网络和手机剩余空间，再输入 tao repair。'
    [[ -d node_modules/express ]] || fail '依赖未装齐，请输入 tao repair 重试。'
    printf '%s\n' "$signature" > "$deps"
fi

say '4/4  正在启动酒馆，请保持 Termux 运行'
printf '%s\n' '如果没有自动跳转，等启动完成后打开 http://127.0.0.1:8000' \
    '按 Ctrl+C 停止。下次输入 tao 启动，输入 tao update 更新。'
exec node server.js --listen=false --port=8000 --browserLaunchEnabled=true --browserLaunchHostname=127.0.0.1
