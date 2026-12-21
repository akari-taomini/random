# 🍑 桃mini · 安卓一键装酒馆

适合第一次在安卓手机上安装 SillyTavern 的人。手机本地运行，不用电脑。第一次安装需要能访问 GitHub、Termux 软件源和 npm。模型和 API 需要自己配置。

## 第一次安装

首次安装和运行环境损坏时，脚本会先升级 Termux 内的全部软件包，再补齐依赖。使用默认软件包管理器时会保留已有配置，遇到需要卸载软件包的升级会停下。已有其他项目时请先备份重要内容。日常启动检查正常时会跳过这一步。

1. 从 [F-Droid](https://f-droid.org/packages/com.termux/) 或 [Termux 官方发布页](https://github.com/termux/termux-app/releases) 下载并安装 Termux。
2. 打开 Termux，等初始化完成，长按屏幕粘贴下面**一整行**，按回车。下载期间请留在 Termux。

```bash
f=$(mktemp) && curl -fL --retry 2 https://raw.githubusercontent.com/akari-taomini/random/st/android/tao.sh -o "$f" && bash "$f"
```

3. 等酒馆启动，浏览器会尝试自动打开。如果没有跳转，看到终端出现 `Go to` 后，手动打开 [手机本地酒馆](http://127.0.0.1:8000)。使用时保留 Termux 在后台运行。

## 第二次怎么开

打开 Termux，输入 **`tao`** 回车。如果上一次还在运行，直接打开浏览器里的酒馆页面就行。

| 想做什么 | 怎么做 |
| --- | --- |
| 停止酒馆 | 在启动酒馆的 Termux 窗口按额外按键栏的 CTRL，再按 C |
| 更新酒馆并启动 | 停止后输入 `tao update` |
| 重新检查和安装依赖 | 停止后输入 `tao repair` |
| 查看命令 | 输入 `tao help` |

## 遇到问题

- **旧版安装卡在第 1 步，出现 `libcrypto.so.4` 或 `CANNOT LINK EXECUTABLE`**　如果已提示「快捷命令已就绪」，在 Termux 执行 `pkg upgrade -y -o Dpkg::Options::=--force-confold && tao`，升级后继续安装。若连 `pkg` 都因 curl 缺库无法运行，在默认 apt 环境下试 `apt update && apt full-upgrade && tao`。旧版的 `tao` 不会自动更新，要换新版启动器可重新粘贴首次安装命令。
- **一开始 curl 就报错**　确认 Termux 可以访问 raw.githubusercontent.com，再粘贴整行安装命令。若提示找不到 curl，先执行 `apt update && apt full-upgrade && apt install curl`。
- **安装时网络断开**　看到「快捷命令已就绪」后，恢复网络再输入 `tao` 即可重试。若 Termux 软件源不可用，输入 `termux-change-repo` 选择可用的镜像。
- **提示已有酒馆**　脚本只管理自己安装的目录。原来装过酒馆的请沿用原启动方式，不要删除已有目录。
- **浏览器打不开**　确认 Termux 还在运行，查看终端最下面的报错。如果提示 8000 被占用，先检查其他终端是否已启动酒馆。
- **切到后台就停了**　在手机系统设置里允许 Termux 后台运行，检查省电限制。

## 脚本做了什么

[查看完整脚本](./tao.sh) · [SillyTavern 官方安卓文档](https://docs.sillytavern.app/installation/android-%28termux%29/)

- 在 Termux 的 `$PREFIX/bin` 下保存 `tao` 命令，检查 Git、Node.js、npm 和 32 位 ARM 所需的 esbuild。无需 root 或共享存储权限。
- 从 [官方 release 分支](https://github.com/SillyTavern/SillyTavern/tree/release) 安装至 `~/SillyTavern`。首次下载成功后才移入目标目录。仅监听本机，启动时指定 8000 端口。
- 依赖按官方启动脚本的选项安装。普通启动时，若依赖清单与 Node.js 版本未变且基础依赖仍在，会跳过 npm 安装。
- 更新仅允许快进合并，检测到已跟踪文件有本地修改时停止。不会强制重置、自动改写 shell 启动文件或安装第三方插件。重新执行安装命令可以更新 `tao` 启动器。
- **卸载 Termux 或清除其应用数据会丢失本地酒馆。** 操作前请把 `~/SillyTavern/data` 和 `config.yaml` 等重要内容备份到 Termux 以外的位置。备份可能包含 API 密钥，请妥善保管。

开发测试可在装有 Bash、Git、Node.js 20+、npm 和 flock 的 Linux 环境执行 `bash android/test.sh`。测试使用本地模拟仓库和临时目录，不下载真实酒馆，也不验证 Android 的浏览器跳转。
