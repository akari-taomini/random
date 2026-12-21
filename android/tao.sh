#!/data/data/com.termux/files/usr/bin/bash
# tao-st | 桃mini · 安卓酒馆
set -Eeuo pipefail
umask 077

say() { printf '\n🍑 %s\n' "$*"; }
fail() { printf '\n[已停止] %s\n' "$*" >&2; exit 1; }
usage() {
    printf '%s\n' '启动    打开酒馆' '更新    更新官方稳定版并启动' \
        '修复    重新检查安装依赖并启动' '扩容    选择或恢复酒馆内存上限' '启动 引导    启动并重看 MT 授权步骤' 'Ctrl+C  在酒馆所在的终端停止服务'
}
case ${0##*/} in
    更新) mode=update ;;
    修复) mode=repair ;;
    扩容) mode=memory ;;
    *) mode=start ;;
esac
case ${1:-} in
    引导) [[ $mode == start ]] || { usage; exit 2; }; mode=guide; shift ;;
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
if [[ $mode == memory ]]; then
    flock -n 9 || fail '请先在运行酒馆的窗口按 Ctrl+C 停止酒馆，再输入「扩容」。'
else
    flock -n 9 || fail '已有安装或酒馆正在运行。请打开 http://127.0.0.1:8000 或回原窗口查看。'
fi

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
    for name in 更新 修复 扩容; do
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
    for name in 更新 修复 扩容; do
        target="$PREFIX/bin/$name"
        if [[ ! -L "$target" ]]; then ln -sT -- 启动 "$target"; fi
    done
    say '快捷命令已就绪。下次打开酒馆或下载中断后，输入「启动」回车即可。'
fi

# Adapted offline from akari-taomini/expand/tavern-memory.cjs (4f344b1).
# Keep the selected limit out of the upstream working tree. Never source it.
memory_file="$app/.git/tao-memory-mib"
if [[ $mode == memory ]]; then
    command -v node >/dev/null || fail '请先用「启动」装好 Node.js。'
    exec node --input-type=commonjs -e "$(cat <<'MEMORY_JS'
'use strict';

// No packages required. Run with the Node.js already used by SillyTavern.
const fs = require('node:fs');
const os = require('node:os');
const crypto = require('node:crypto');
const readline = require('node:readline');

const palette = { title: '1;35', info: '36', success: '1;32', warning: '1;33', error: '1;31', strong: '1;37', muted: '90' };
function color(kind, text, stream = process.stdout) {
  if (!stream.isTTY || process.env.NO_COLOR !== undefined || process.env.TERM === 'dumb') return text;
  return `\x1b[${palette[kind]}m${text}\x1b[0m`;
}
function section(text) { console.log(`\n${color('title', `── ${text} ──`)}`); }

function fail(message) { throw new Error(message); }
async function configure(){
  const file=process.argv[1];
  const sizes=['0','2048','4096','8192','16384'];
  const total=Math.floor(os.totalmem()/1048576);
  const wide=['x64','arm64','ppc64','s390x','riscv64','loong64'].includes(process.arch);
  const label=s=>s==='0'?'Node.js 默认值':s+' MiB';
  let old='0';
  if(fs.existsSync(file)){
    const info=fs.lstatSync(file);
    if(!info.isFile() || info.size>32) fail('设置文件异常，请检查 '+file);
    old=fs.readFileSync(file,'utf8').trim();
  }
  section('酒馆内存上限设置');
  console.log('当前设置：'+(sizes.includes(old)?label(old):'无效，启动时使用默认值'));
  console.log('Node.js 架构：'+process.arch+'    系统总内存：'+total+' MiB');
  console.log(color('warning','只调整 Node.js 老生代内存上限。请给安卓系统和其他应用留出余量。'));
  console.log(color('info','  [0]  恢复默认'));
    console.log([
      color('success', '  [1]   2048 MiB'),
      color('info',    '  [2]   4096 MiB'),
      color('warning', '  [3]   8192 MiB'),
      color('title',   '  [4]  16384 MiB'),
    ].join('\n'));
  const rl=readline.createInterface({input:process.stdin,output:process.stdout});
  const lines=rl[Symbol.asyncIterator]();
  async function ask(q){
    process.stdout.write(q);
    const {done,value}=await lines.next();
    return done?'':value.trim();
  }
  try {
    const choice=await ask('输入编号 0–4，直接回车取消：');
    if(!choice) return console.log('已取消。');
    if(!/^[0-4]$/.test(choice)) fail('请输入 0 至 4 的编号，设置未变。');
    const size=sizes[Number(choice)];
    if(size!=='0'){
      if(!wide && +size>2048) fail('此架构只支持本工具的 2048 MiB 档。');
      if(+size>=total) fail('所选上限达到或超过系统总内存，请选更小的档位。');
      if(+size>total/2) console.log(color('warning','此档超过总内存的一半，可能增加应用被系统关闭的风险。'));
    }
    if(old===size) return console.log('已经是该设置。输入「启动」打开酒馆。');
    console.log('新设置：'+label(size));
    if((await ask('输入 y 确认，其他输入取消：')).toLowerCase()!=='y') return console.log('已取消，设置未变。');
    if(size==='0'){
      fs.unlinkSync(file);
    }else{
      const tmp=file+'.'+crypto.randomBytes(8).toString('hex');
      fs.writeFileSync(tmp,size+'\n',{flag:'wx',mode:0o600});
      try { fs.renameSync(tmp,file); } finally { fs.rmSync(tmp,{force:true}); }
    }
    console.log(color('success','已保存：'+label(size)+'。输入「启动」后生效。'));
  } finally {rl.close()}
}
configure().catch(e=>{console.error(color('error',e.message,process.stderr));process.exitCode=1});
MEMORY_JS
)" "$memory_file"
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
# The guide never reads or shares the user's files. It only opens a fixed app.
# Close the inherited lock fd so the guide cannot keep the tavern locked.
browser=true
if [[ ( ! -f .git/mt-guide-v2-seen || $mode == guide ) ]] && command -v termux-open-url >/dev/null; then
    browser=false
    node --input-type=commonjs - "$$" 9>&- <<'GUIDE_JS' &
const http = require('node:http');
const fs = require('node:fs');
const {execFile} = require('node:child_process');
const {randomBytes} = require('node:crypto');
const parent = Number(process.argv[2]);
const home = 'http://127.0.0.1:8000';
const route = '/' + randomBytes(18).toString('hex');
const uid = /^\d+$/.test(process.env.TERMUX__USER_ID) ? process.env.TERMUX__USER_ID : '0';
const run = (cmd, args, done) => execFile(cmd, args, {timeout:6000}, (err,out,stderr) =>
    done(!err && !/error:|exception|unable to resolve|does not exist/i.test(out + stderr)));
const page = `<!doctype html>
<html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>酒馆已就绪</title>
<style>
*{box-sizing:border-box}body{margin:0;background:#f5f3ee;color:#233a38;font:16px/1.6 system-ui,sans-serif}
main{width:min(100%,460px);margin:auto;padding:clamp(18px,5vh,60px) 20px 24px}
header{display:flex;align-items:center;gap:10px}svg{width:39px;height:42px}
h1,h2,p{margin:0}h1{font-size:25px;letter-spacing:.05em}h2{font-size:18px}
p,footer{font-size:14px;color:#536562}p{margin:7px 0 15px}
#go,button{display:block;text-align:center;background:#234f48;border:1px solid #234f48;
color:white;width:100%;padding:12px;border-radius:13px;text-decoration:none;font:600 16px/1.5 system-ui}
section{margin:22px 0 14px;background:#fffefa;padding:18px;border:1px solid #deded6;border-radius:20px}
button{background:transparent;color:#234f48;cursor:pointer}button:disabled{opacity:.65}
ol{padding-left:1.4em;margin:12px 0 15px}li{margin:8px 0;font-size:15px}
li::marker{color:#9b553f;font-weight:bold}footer{text-align:center}
#download{display:block;text-align:center;padding:10px 0;color:#265d54;font-size:15px;text-underline-offset:4px}
details{border-top:1px solid #e2e6df;font-size:15px;overflow-wrap:anywhere}
summary{padding:12px 0;cursor:pointer;font-weight:600}
details p{margin:0 0 12px}details ol{margin-top:0}
.warn{color:#85432e}section{padding-bottom:8px}
#hint:not(:empty){margin-top:12px;color:#82402e;font-size:14px}
</style>
<main>
<header><svg viewBox="0 0 48 48" aria-hidden="true"><path fill="#428273" d="M22 14Q12 13 10 3Q23 1 26 12Q31 1 42 5Q37 14 24 15"/><path fill="#f3ad94" d="M24 14C5 6-6 32 24 45C54 33 43 5 24 14"/><path fill="none" stroke="#b96650" stroke-width="2" stroke-linecap="round" d="M24 14Q34 24 26 35"/></svg><h1>酒馆已就绪</h1></header>
<p>保留 Termux 在后台运行。下次打开 Termux，输入「启动」就行。</p>
<a href="http://127.0.0.1:8000/" id="go">进入酒馆</a>
<section><h2>MT 管理器能做什么？</h2>
<p>用它可以查看酒馆文件、修改配置，或备份整个 <b>data</b> 文件夹，换手机时带走角色卡、聊天记录、世界书和预设。只想聊天，直接点上方「进入酒馆」就好。</p>
<p class="warn"><b>卸载或清除 Termux 数据前，记得先备份。</b> 安装 MT 不会自动备份。</p>
<button id="mt">打开 MT 管理器</button>
<div role="status" id="hint"></div>
<a id="download" href="https://mt.cc/download/" target="_blank" rel="noopener noreferrer">还没安装？去 MT 官网下载 ↗</a>
<details open><summary>第一次用，怎么找到酒馆？</summary>
<ol><li>在 MT 左上角点 <b>☰</b>，再点侧栏右上角的 <b>⋮</b>，选「添加本地存储」。</li>
<li>在系统文件选择器点 <b>☰</b>，选 <b>Termux</b>，进入 <b>SillyTavern</b>。</li>
<li>点「使用此文件夹」或「选择」，再点「允许」。切回本页即可进入酒馆。</li></ol>
<p>MT 能读写所选文件夹，请只选 SillyTavern。</p></details>
<details><summary>怎么备份 data 和换机恢复？</summary>
<p class="warn">备份可能含私聊和 API 密钥，请加密保存，别把整包发给别人。</p>
<ol><li>回到运行酒馆的 Termux 窗口，按 <b>Ctrl+C</b> 停止酒馆。</li>
<li>在 MT 一侧打开 <b>SillyTavern</b>，另一侧在手机内部存储的 <b>Documents</b> 下新建带日期的备份文件夹。</li>
<li>长按整个 <b>data</b> 文件夹，选「复制」到备份文件夹。不要剪切。若改过服务器配置，另存一份 <b>config.yaml</b>。</li>
<li>打开副本，检查账号文件夹、角色卡和聊天记录是否齐全。换机或重置手机前，再把备份转到自己能访问的另一台设备。</li></ol>
<p><b>恢复时</b>，在新手机装好酒馆并停止运行。先把新机原有的 data 改名留存，再将备份里的 data 整个复制到 SillyTavern 下。默认路径应为 <b>SillyTavern/data/default-user</b>，避免套成 data/data。输入「启动」核对记录。</p>
</details></section>
<footer>这份引导只在首次显示。重看请用「启动 引导」。</footer></main>
<script>
const mt=document.querySelector('#mt'), hint=document.querySelector('#hint');
mt.onclick=async()=>{
 mt.disabled=true;
 hint.textContent='没有跳转？请从桌面打开 MT，或点下方链接下载正式版。';
 try{
   const result=await fetch(location.pathname+'/mt',{method:'POST',headers:{'X-Guide':'1'}});
   if(!result.ok) throw Error();
 }catch{hint.textContent='未能打开 MT。已安装请从桌面打开，未安装可点下方链接下载正式版。也可以直接进入酒馆。'}
 finally{mt.disabled=false}
};
document.querySelector('#go').onclick=()=>{fetch(location.pathname+'/done',{method:'POST',headers:{'X-Guide':'1'},keepalive:true}).catch(()=>{})};
</script></html>`;
let origin, busy=false;
const guide = http.createServer((req,res)=>{
    res.setHeader('Cache-Control','no-store');
    res.setHeader('Referrer-Policy','no-referrer');
    res.setHeader('Content-Security-Policy',"default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; connect-src 'self'; frame-ancestors 'none'; base-uri 'none'");
    const end=code=>{res.writeHead(code);res.end()};
    if ('http://'+req.headers.host!==origin) return end(403);
    if(req.method==='GET' && req.url===route){
        res.setHeader('Content-Type','text/html; charset=utf-8');
        res.end(page);
        try{fs.writeFileSync('.git/mt-guide-v2-seen','1',{flag:'wx'})}catch{}
        return;
    }
    if(req.method!=='POST'||req.headers.origin!==origin||req.headers['x-guide']!=='1') return end(403);
    if(req.url===route+'/done'){end(204);setTimeout(()=>process.exit(0),250);return}
    if(req.url!==route+'/mt'||busy) return end(404);
    busy=true;
    run('am',['start','--user',uid,'-a','android.intent.action.MAIN','-c','android.intent.category.LAUNCHER','-p','bin.mt.plus'],
        ok=>{busy=false;end(ok?204:503)});
});
function open(url) {
    console.log('浏览器没有自动打开时，请访问 '+url);
    run('termux-open-url',[url],ok=>{if(!ok) console.log('请点击上方链接。')});
}
guide.on('error',()=>{ open(home); setTimeout(()=>process.exit(0),7000) });
setInterval(()=>{if(process.ppid!==parent)process.exit(0)},1000);
setTimeout(()=>process.exit(0),15*60*1000);
function waitForTavern(){
    const req=http.get(home+'/',{agent:false,timeout:2500},resp=>{
        resp.resume();
        guide.listen(0,'127.0.0.1',()=>{
            origin='http://127.0.0.1:'+guide.address().port;
            console.log('首次引导仅本机可用，15 分钟后关闭。酒馆会继续运行。');
            open(origin+route);
        });
    });
    req.on('timeout',()=>req.destroy());
    req.on('error',()=>setTimeout(waitForTavern,600));
}
waitForTavern();
GUIDE_JS
fi
memory_args=()
if [[ -f "$memory_file" && ! -L "$memory_file" ]]; then
    limit=''
    IFS= read -r -n 6 limit < "$memory_file" || :
    case "$limit" in
        2048|4096|8192|16384)
            memory_args=("--max-old-space-size=$limit")
            say "酒馆内存上限（老生代）：$limit MiB" ;;
        *) say '内存设置无效，使用默认值。可输入「扩容」重新设置。' ;;
    esac
fi
exec node "${memory_args[@]}" server.js --listen=false --port=8000 --browserLaunchEnabled="$browser" --browserLaunchHostname=127.0.0.1
