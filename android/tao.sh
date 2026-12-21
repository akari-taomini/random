#!/data/data/com.termux/files/usr/bin/bash
# tao-st | 桃mini · 安卓酒馆
set -Eeuo pipefail
umask 077

say() { printf '\n🍑 %s\n' "$*"; }
fail() { printf '\n[已停止] %s\n' "$*" >&2; exit 1; }
usage() {
    printf '%s\n' '启动    打开酒馆' '更新    更新官方稳定版并启动' \
        '修复    重新检查安装依赖并启动' 'Ctrl+C  在酒馆所在的终端停止服务'
}
case ${0##*/} in
    更新) mode=update ;;
    修复) mode=repair ;;
    *) mode=start ;;
esac
case ${1:-} in
    帮助|help|-h|--help) usage; exit 0 ;;
    '') ;;
    *) usage; exit 2 ;;
esac
(( $# == 0 )) || { usage; exit 2; }
[[ ${PREFIX:-} == */com.termux/files/usr && -x "$PREFIX/bin/bash" ]] && command -v pkg >/dev/null ||
    fail '请在安卓手机的 Termux 中运行。'
[[ -d "$HOME" && "$HOME" != / ]] || fail '找不到 Termux 主目录。'
script=$(realpath -- "$0")
cd "$HOME"
repo=https://github.com/SillyTavern/SillyTavern.git
app="$HOME/SillyTavern"
launcher="$PREFIX/bin/启动"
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
    fail '未找到酒馆。请先输入「启动」完成安装。'
fi

# Install the Chinese commands without changing shell startup files.
# Leave any existing legacy launcher in place for old shortcuts.
if [[ ! "$script" -ef "$launcher" ]]; then
    if [[ -e "$launcher" || -L "$launcher" ]]; then
        [[ -f "$launcher" && ! -L "$launcher" ]] && grep -Fxq '# tao-st | 桃mini · 安卓酒馆' "$launcher" ||
            fail '已有同名命令「启动」，已停止以免覆盖。'
    fi
    for name in 更新 修复; do
        target="$PREFIX/bin/$name"
        if [[ -e "$target" || -L "$target" ]]; then
            [[ -L "$target" && $(readlink -- "$target") == 启动 ]] ||
                fail "已有同名命令「$name」，已停止以免覆盖。"
        fi
    done
    temp_bin=$(mktemp "$PREFIX/bin/.tao.XXXXXXXX")
    { printf '#!%s/bin/bash\n' "$PREFIX"; tail -n +2 -- "$script"; } > "$temp_bin"
    chmod 700 "$temp_bin"
    mv -fT -- "$temp_bin" "$launcher"
    temp_bin=''
    for name in 更新 修复; do
        target="$PREFIX/bin/$name"
        if [[ ! -L "$target" ]]; then ln -sT -- 启动 "$target"; fi
    done
    say '快捷命令已就绪。下次打开酒馆或下载中断后，输入「启动」回车即可。'
fi

say '1/4  检查手机运行环境'
node_ok() { node -e 'process.exit(Number(process.versions.node.split(".")[0]) >= 20 ? 0 : 1)'; }
needs_esbuild() { [[ $(dpkg --print-architecture) == arm ]] && ! command -v esbuild >/dev/null; }
runtime_ok() {
    node_ok && npm --version && git --version && ! needs_esbuild
}
# Termux is rolling-release. Refreshing the index alone leaves old shared
# libraries installed. Upgrade before adding packages, then recheck binaries.
if ! managed || ! runtime_ok >/dev/null 2>&1; then
    say '正在升级 Termux 软件包（含 OpenSSL），保留已有配置。请勿关闭窗口。'
    opts=(-y --no-remove -o Dpkg::Options::=--force-confold)
    if [[ ${TERMUX_APP_PACKAGE_MANAGER:-apt} == pacman ]]; then
        opts=(--noconfirm)
    fi
    DEBIAN_FRONTEND=noninteractive pkg upgrade "${opts[@]}" ||
        fail 'Termux 升级失败，已暂停安装。请检查上方报错，运行 pkg upgrade 成功后再输入「启动」。'
    hash -r
    packages=()
    git --version >/dev/null 2>&1 || packages+=(git)
    if ! node_ok >/dev/null 2>&1; then
        if dpkg-query -W -f='${Status}' nodejs 2>/dev/null | grep -q 'install ok installed'; then
            packages+=(nodejs)
        else
            packages+=(nodejs-lts)
        fi
        packages+=(npm)
    elif ! npm --version >/dev/null 2>&1; then
        packages+=(npm)
    fi
    if needs_esbuild; then packages+=(esbuild); fi
    if (( ${#packages[@]} )); then
        DEBIAN_FRONTEND=noninteractive pkg install "${opts[@]}" openssl "${packages[@]}" ||
            fail 'Termux 软件包安装失败。检查网络，或运行 termux-change-repo 换源后再输入「启动」。'
        hash -r
    fi
fi
# Include the native loader's stderr in the final diagnostic.
node --version || fail 'Node.js 无法运行。若上方提示缺少 libcrypto 或 libssl，请运行 pkg upgrade && pkg reinstall openssl && 启动。'
node_ok || fail '酒馆需要 Node.js 20 或更高版本，请检查上面的版本号。'
npm --version || fail 'npm 无法运行，请查看上方报错。可尝试 pkg reinstall npm && 启动。'
git --version || fail 'Git 无法运行，请查看上方报错。可尝试 pkg upgrade && pkg reinstall git && 启动。'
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
            fail '下载失败。请检查 Termux 能否访问 GitHub，网络恢复后输入「启动」。'
    fi
    [[ -f "$src/server.js" && -f "$src/package.json" && -d "$src/.git" ]] ||
        fail '下载的仓库不完整，请重新运行「启动」。'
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
        fail '有本地修改，已取消更新。保留修改并输入「启动」可继续启动。'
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
        fail '依赖安装失败。请检查 npm 网络和手机剩余空间，再输入「修复」。'
    [[ -d node_modules/express ]] || fail '依赖未装齐，请输入「修复」 重试。'
    printf '%s\n' "$signature" > "$deps"
fi

say '4/4  正在启动酒馆，请保持 Termux 运行'
printf '%s\n' '如果没有自动跳转，等启动完成后打开 http://127.0.0.1:8000' \
    '按 Ctrl+C 停止。下次输入「启动」打开酒馆，输入「更新」升级酒馆。'
exec node server.js --listen=false --port=8000 --browserLaunchEnabled=true --browserLaunchHostname=127.0.0.1
