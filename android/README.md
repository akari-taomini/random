# 🍑 桃mini · 安卓一键装酒馆

适合第一次在安卓手机上安装 SillyTavern 的人。手机本地运行，不用电脑。第一次安装需要能访问 GitHub、Termux 软件源和 npm。模型和 API 需要自己配置。

## 安装或升级启动器

用过本脚本旧版的人，先按 Ctrl+C 停止酒馆，再执行下面的安装命令一次。已安装的酒馆会沿用原目录，旧快捷方式仍然保留。

首次安装和运行环境损坏时，脚本会先升级 Termux 内的全部软件包，再补齐依赖。使用默认软件包管理器时会保留已有配置，遇到需要卸载软件包的升级会停下。已有其他项目时请先备份重要内容。日常启动检查正常时会跳过这一步。

1. 从 [F-Droid](https://f-droid.org/packages/com.termux/) 或 [Termux 官方发布页](https://github.com/termux/termux-app/releases) 下载并安装 Termux。
2. 打开 Termux，等初始化完成，长按屏幕粘贴下面**一整行**，按回车。下载期间请留在 Termux。

```bash
f=$(mktemp) && curl -fL --retry 2 https://raw.githubusercontent.com/akari-taomini/random/st/android/tao.sh -o "$f" && bash "$f"
```

3. 首次启动成功后，浏览器会尝试打开「酒馆已就绪」。点 **进入酒馆** 就可以用。没有自动打开时，点 Termux 里「浏览器没有自动打开时」后面的链接，也可以直接打开 [手机本地酒馆](http://127.0.0.1:8000)。使用时让 Termux 留在后台。

## 可选 · 用 MT 管理酒馆文件

MT 管理器可以查看酒馆文件、修改配置、备份和迁移用户数据。只聊天可以直接点 **进入酒馆**。安装 MT 不会自动备份。

- 已安装 MT 时，点 **打开 MT 管理器**。如果系统拦截跳转或你使用的是共存版，请从桌面打开 MT。
- 未安装时，点 [去 MT 官网下载](https://mt.cc/download/)，选择正式版。安装后切回引导页。

1. 在 MT 左上角点 ☰，再点侧栏右上角 ⋮，选「添加本地存储」。
2. 在弹出的系统文件选择器里点 ☰ → Termux → **SillyTavern**。
3. 点「使用此文件夹」或「选择」，再点「允许」。切回浏览器，点「进入酒馆」。

只选酒馆文件夹就够了。授权后，MT 可以读写该目录中的聊天记录、配置和密钥。安卓要求由 MT 发起目录选择并由你确认。安装脚本不会申请手机共享存储权限、替你授权或复制文件到公共目录。

引导页只监听本机临时端口，点「进入酒馆」后关闭，最迟 15 分钟自动退出。引导页关闭不影响酒馆。日常启动直接打开酒馆。

## 怎么备份 data 和换机恢复

**卸载 Termux、清除应用数据或重置手机前，请先备份并检查副本。** `data` 包含角色卡、聊天记录、世界书、预设和用户设置，也可能含有 API 密钥。请妥善加密保存，别把整个备份包发给别人。

1. 在运行酒馆的 Termux 窗口按 Ctrl+C 停止酒馆。
2. 在 MT 的一侧打开授权过的 `SillyTavern` 文件夹，另一侧打开手机内部存储的 `Documents`，新建一个带日期的文件夹，例如 `酒馆备份-2026-12-21`。
3. 长按整个 `data` 文件夹，选「复制」到备份文件夹。不要剪切。如果改过服务器配置，另存一份同级的 `config.yaml`。`data` 不包括所有全局扩展和服务器插件。
4. 打开副本，核对账号文件夹、角色卡和聊天记录。默认账号下可检查 `data/default-user/characters` 和 `data/default-user/chats`。换机或重置手机前，再把备份转到自己能访问的另一台设备。

**恢复时**，在新手机装好酒馆，停止运行，按上面的步骤在 MT 里找到酒馆。将现有的 `data` 改名留存，例如 `data-恢复前`，再把备份里的整个 `data` 复制到 `SillyTavern` 下。默认路径应为 `SillyTavern/data/default-user`，不要套成 `data/data`。输入 `启动` 核对记录。恢复会切换到备份时的数据，两个目录的聊天记录不会自动合并。

## 第二次怎么开

打开 Termux，输入 **`启动`** 回车。如果上一次还在运行，直接打开浏览器里的酒馆页面就行。

| 想做什么 | 怎么做 |
| --- | --- |
| 停止酒馆 | 在启动酒馆的 Termux 窗口按额外按键栏的 CTRL，再按 C |
| 更新酒馆并启动 | 停止后输入 `更新` |
| 重新检查和安装依赖 | 停止后输入 `修复` |
| 调整或恢复内存上限 | 停止后输入 `扩容` |
| 再看 MT 设置引导 | 停止后输入 `启动 引导` |
| 查看命令 | 输入 `启动 帮助` |

## 可选功能，调整酒馆内存上限

正常使用时保留默认值即可。出现 `JavaScript heap out of memory` 时，可以调整 [Node.js 老生代内存上限](https://nodejs.org/api/cli.html#--max-old-space-sizesize-in-mib)。它不会增加手机物理内存、存储空间或模型上下文长度。

1. 在运行酒馆的 Termux 窗口按 Ctrl+C，再输入 `扩容`。
2. 查看系统总内存和当前设置。输入一个编号，1、2、3、4 分别对应 2048、4096、8192、16384 MiB，0 恢复默认。直接回车取消。请为安卓和其他应用留出足够空间。32 位只支持 2048 MiB 档和默认值，达到或超过总内存的档位会被拒绝。
3. 核对新设置，输入 `y` 确认，然后输入 `启动`。启动时会显示所选上限。

菜单改编自 [expand 内存工具](https://github.com/akari-taomini/expand/blob/4f344b1f5f64bdd01efa7c9ea0b89fcabf154cad/tavern-memory.cjs)，直接随启动器安装，可离线设置。因为本启动器直接运行 Node.js，设置保存在本机 `.git/tao-memory-mib`，不修改 `start.sh`。更新酒馆时保留，单独迁移 `data` 后需在新机重新设置。

若之前用手动别名把「启动」指向旧版 `tao`，输入 `command 启动` 可直接运行新版命令。旧启动器用户请先按本页开头的步骤升级启动器，单独输入「更新」只更新酒馆。

## 遇到问题

- **之前手工加过中文别名**　如果 `启动 引导` 显示旧版帮助，停止后输入 `command 启动 引导`，可跳过旧别名。

- **出现 `libcrypto.so.4` 或 `CANNOT LINK EXECUTABLE`**　在 Termux 执行 `pkg upgrade -y -o Dpkg::Options::=--force-confold`。若连 `pkg` 都因 curl 缺库无法运行，在默认 apt 环境下试 `apt update && apt full-upgrade`。升级完成后重新粘贴上面的安装命令。
- **一开始 curl 就报错**　确认 Termux 可以访问 raw.githubusercontent.com，再粘贴整行安装命令。若提示找不到 curl，先执行 `apt update && apt full-upgrade && apt install curl`。
- **安装时网络断开**　看到「快捷命令已就绪」后，恢复网络再输入 `启动` 即可重试。若 Termux 软件源不可用，输入 `termux-change-repo` 选择可用的镜像。
- **提示已有酒馆**　脚本只管理自己安装的目录。原来装过酒馆的请沿用原启动方式，不要删除已有目录。
- **浏览器打不开**　确认 Termux 还在运行，查看终端最下面的报错。如果提示 8000 被占用，先检查其他终端是否已启动酒馆。
- **切到后台就停了**　在手机系统设置里允许 Termux 后台运行，检查省电限制。

## 脚本做了什么

[查看完整脚本](./tao.sh) · [SillyTavern 官方安卓文档](https://docs.sillytavern.app/installation/android-%28termux%29/)

- 在 Termux 的 `$PREFIX/bin` 下保存 `启动`、`更新`、`修复`、`扩容` 四个命令，检查 Git、Node.js、npm 和 32 位 ARM 所需的 esbuild。无需 root 或共享存储权限。
- 从 [官方 release 分支](https://github.com/SillyTavern/SillyTavern/tree/release) 安装至 `~/SillyTavern`。首次下载成功后才移入目标目录。仅监听本机，启动时指定 8000 端口。
- 依赖按官方启动脚本的选项安装。普通启动时，若依赖清单与 Node.js 版本未变且基础依赖仍在，会跳过 npm 安装。
- 更新仅允许快进合并，检测到已跟踪文件有本地修改时停止。不会强制重置、自动改写 shell 启动文件或安装第三方插件。重新执行安装命令可以更新启动器。
- **卸载 Termux 或清除其应用数据会丢失本地酒馆。** 操作前请把 `~/SillyTavern/data` 和 `config.yaml` 等重要内容备份到 Termux 以外的位置。备份可能包含 API 密钥，请妥善保管。

开发测试可在装有 Bash、Git、Node.js 20+、npm 和 flock 的 Linux 环境执行 `bash android/test.sh`。测试使用本地模拟仓库和临时目录，模拟浏览器唤起与 MT 有无安装，检查引导页退出、重复启动和原有数据保留。不会下载真实酒馆。安卓系统的跳转和目录授权需要真机验证。
