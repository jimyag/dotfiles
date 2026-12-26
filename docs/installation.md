# 环境安装

## Mac 按角色选择工具

在公开仓库根目录用 `task mac:plan ROLES=developer,operations` 预览，确认后用 `task mac:install ROLES=developer,operations` 安装。无需应用个人配置。也可直接执行 `python3 scripts/mac_roles.py developer,operations`，只有显式追加 `--install` 才执行安装。需要 Python 3.9+，安装时需要 Homebrew 和 jd，含 Node 工具的角色还需要可用的 node 和 npm。

角色沿用 [NixOS 的用途分类](../nix/README.md)，具体软件按平台区分。Mac 的 workstation 包含 base、terminal、developer、operations、data、android、media、maker、desktop、office、agents。personal、printing 和 extras 按需选择。Mac 的 extras 包含 Chezmoi 和额外的 Agent 工具。多个角色以逗号分隔，不会卸载未选择的工具或主动重启服务。

角色标注直接写在 `home/Brewfile`、`home/dot_config/jd/macos-tools` 和 `home/dot_config/jd/npm-tools` 的 `# role: 名称` 分段中。同一个软件只声明一次。现有整机恢复仍读取完整清单，不按角色过滤。

## 公开服务器用户环境

已安装 Nix 的 Debian 或 Ubuntu 上，以目标用户运行已审阅的 `bash install.sh --profile server --plan` 预览。去掉 `--plan` 后才激活。通过 `WORKSTATION_REV` 指定公开仓库的完整提交号。脚本首次检出到 `~/src/github.com/jimyag/dotfiles`，已有检出保持在当前提交，有改动或提交号不匹配时停止。也可以在公开仓库执行下面的命令。

```bash
task diff PROFILE=server
task switch PROFILE=server
task verify PROFILE=server
task rollback
```

`base`、`developer` 和 `desktop` 也可单独选择。该入口不需要私仓或 sudo，不运行 Chezmoi、apt、jd 和服务器初始化脚本，不改 sshd、防火墙和登录 Shell。切换前先处理与已有 Bash 文件的冲突。回滚需要已有的上一代，首次接管保留原配置。无参数的旧入口仍为 Chezmoi 恢复流程。

## NixOS

使用 `WORKSTATION_REV` 指定私仓完整提交号，建议同时固定引导脚本的公开提交。已有仓库与指定提交不一致时会停止。私仓采用稀疏检出，GitHub 设备登录仍需有私仓访问权限。

已安装的 x86_64 NixOS 使用单独入口。普通用户运行固定提交的 `bash install.sh --private --host 主机名 --profile workstation`，需要可用的 nix-shell、nixpkgs 和 sudo。通过 GitHub 设备登录访问私仓，检出至 `~/src/github.com/jimyag/p-dotfiles`（0700），按私仓记录检出公开子模块，交给私仓的 `task init`。用户配置由 Home Manager 应用。NixOS 无需 Chezmoi，也不执行下方的 apt、JD、Zsh、SSH 和网络初始化脚本。设备和许可要求见私仓说明。

脚本需由 root 或具备 sudo 权限的用户通过 Bash 执行。非 root 用户先运行 `sudo -v`。Linux 会安装软件、配置系统并应用 dotfiles；macOS 会应用配置、安装 Shell 插件，并通过 jd 安装 `~/.config/jd/macos-tools` 和 `~/.config/jd/npm-tools` 中的命令行工具。应用和扩展保留在 Brewfile 中。

Linux 上存在 `sshd` 时，应用 SSH 安全配置要求目标用户的 `~/.ssh/authorized_keys` 非空，否则会停止。已部署的机器应先确认公钥登录可用；新用户可通过下方的 `GITHUB_USER` 导入公钥。

## 安装

```bash
curl -fsSL https://raw.githubusercontent.com/jimyag/dotfiles/main/install.sh | bash
```

或者使用 wget：

```bash
wget -qO- https://raw.githubusercontent.com/jimyag/dotfiles/main/install.sh | bash
```

通过 CNB 下载 jd 和它管理的发布二进制（包含首次安装的 chezmoi）：

```bash
curl -fsSL https://dotfiles.jimyag.com | bash -s -- --cnb
# 本地安装
./install.sh --cnb
```

也可以设置 `JD_DOWNLOAD_SOURCE=cnb`，手动运行 `chezmoi apply` 时同样有效。该选择只对本次安装及其子进程有效，后续单独使用 jd 时仍需 `jd --cnb` 或该环境变量。已有 chezmoi 会直接复用。

CNB 仅镜像最新发布二进制，缺少镜像或仅支持包管理器的工具会报错，不回退到上游。macOS 完整工具清单含 Brew、Go、npm 安装项，不能保证在 CNB 模式下全部完成。安装脚本本身、dotfiles 仓库、Shell 插件、APT、uv/PyPI 以及 Docker、Tailscale、ZeroTier 仍使用原有来源。

## 默认安装清单

Linux 默认安装以下工具：

- APT：zsh、bash-completion、hstr、coreutils、gawk、ripgrep、fd-find、tree、bat、unzip、bzip2、vim、neovim、git、git-lfs、tig、htop、dnsutils、net-tools、iperf3、ifstat、mtr-tiny、socat、telnet、curl、wget、httpie、jq、tmux、fail2ban。
- jd：gh、zoxide、yq（Mike Farah 版本）、zellij、croc、nexttrace、mihomo、uv、fzf、eza、Yazi、tldr、yt-dlp、Starship。fzf 使用官方二进制，以支持 Shell 集成所需的 `--zsh`。Yazi、tldr 和 x86_64 的 eza 使用 musl 构建，ARM64 的 eza 使用 GNU 构建；Yazi 的 Linux 构建选择保留在本地 jd registry 中。
- uv：pre-commit、git-filter-repo，避免 APT 的 nodeenv 依赖拉入编译工具，并支持 Debian 11。
- Shell：oh-my-zsh、zsh-autosuggestions、fast-syntax-highlighting、zsh-wakatime，以及仓库中的 zsh 配置。提示符使用 Starship，oh-my-zsh 只负责插件与 Shell 配置。
- 服务与系统：Docker 官方一键脚本（get.docker.com）、非 root 用户加入 docker 组、Tailscale、ZeroTier、IPv4/IPv6 转发、禁用 SSH 密码和交互式认证，以及 Fail2ban 配置。SSH 配置在重载前校验；Tailscale、ZeroTier 安装后仍需自行登录或加入网络，WSL 会跳过这两个工具；mihomo 只安装命令，不写入代理配置或启动服务。

默认不安装 glab、splitrail、Rust、Node、Go 开发工具、AI CLI、Kubernetes CLI、QEMU 和媒体处理工具。Linux 不下发桌面和 AI 配置；Neovim 使用系统包和默认配置，避免开发环境的插件自动下载工具链。已有软件不自动卸载。

`jd` 和 `uv` 安装到 `~/.local/bin`，`batcat`、`fdfind` 分别映射为 `bat`、`fd`。Python 是 httpie、pre-commit、fail2ban 等工具的依赖，`python3-systemd` 用于 fail2ban 读取 SSH 日志。可以设置 `GITHUB_TOKEN`，避免多个安装共用出口 IP 时触发 GitHub API 限流。

## 从本地仓库安装

如果已经克隆了仓库到本地：

```bash
./install.sh
```

## 安装参数与 Linux 用户

脚本需由 root 或具备 sudo 权限的用户执行。在 Linux 上可通过环境变量创建带 sudo 的用户，并将指定 GitHub 用户的公钥写入其 `~/.ssh/authorized_keys`（仅 Linux，macOS 不创建用户）：

| 变量 | 说明 |
|------|------|
| `CHEZMOI_SOURCE` | 使用指定的本地源目录，优先于 `CHEZMOI_REPO` |
| `CHEZMOI_REPO` | 使用指定 GitHub 用户名或仓库 URL；未设置时优先使用检测到的本地仓库，否则使用 `jimyag` |
| `CREATE_USER` | Linux 上创建或复用指定用户，并以该用户应用配置；新建用户获免密码 sudo 权限，不设置时使用当前用户 |
| `GITHUB_USER` | 配合 `CREATE_USER`，将该 GitHub 用户的公钥合并到目标用户的 `authorized_keys`；不设置则不拉取 |
| `SET_HOSTNAME` | Linux 上有 `hostnamectl` 时设置主机名；不设置则保留原值 |
| `GITHUB_TOKEN` | 为 CLI 安装脚本和 GitHub API 请求提供认证，减少共享出口的限流 |
| `JD_DOWNLOAD_SOURCE` | `cnb` 等同于 `--cnb`，默认 `github`；传递给创建用户后的安装及所有 jd 子进程 |

创建用户 `jimyag` 并写入其 GitHub 公钥：

```bash
curl -fsSL https://raw.githubusercontent.com/jimyag/dotfiles/main/install.sh | CREATE_USER=jimyag GITHUB_USER=jimyag bash
```

创建自定义用户并导入公钥（示例：`myuser`）：

```bash
curl -fsSL https://raw.githubusercontent.com/jimyag/dotfiles/main/install.sh | CREATE_USER=myuser GITHUB_USER=myuser bash
```

从本地仓库安装并设置主机名：

```bash
CREATE_USER=myuser GITHUB_USER=myuser SET_HOSTNAME=myserver ./install.sh
```

只创建用户时省略 `GITHUB_USER`；目标用户仍需自行准备公钥，才能通过 SSH 安全配置检查。远程管道安装的参数放在 `bash` 前，本地安装的参数放在 `./install.sh` 前。

## 手动安装

```bash
chezmoi init jimyag
chezmoi diff
chezmoi apply -v
```

手动应用也会执行适用的 Chezmoi 脚本。macOS 如需安装 Brewfile 中的软件，先检查清单，再执行：

```bash
brew bundle --file="$(chezmoi source-path)/Brewfile"
```

## 复用说明

如果想基于这个仓库维护自己的 dotfiles，可以先用 chezmoi 初始化到本地，再将远端改为自己的仓库：

```bash
chezmoi init jimyag
cd "$(chezmoi source-path)"
git remote set-url origin git@github.com:<your-user>/<your-dotfiles-repo>.git
```

之后至少检查并替换这些个人化内容：

- `home/dot_gitconfig` 中的 Git 用户名和邮箱
- README 和安装命令里的 `jimyag/dotfiles`
- `install.sh` 中未设置 `CHEZMOI_REPO` 时的默认 `chezmoi init --apply jimyag`
- `docs/private-public-repo-management.md` 和脚本提示里的示例仓库地址

也可以不修改脚本默认值，安装时显式指定自己的仓库：

```bash
CHEZMOI_REPO=<your-user>/<your-dotfiles-repo> ./install.sh
```

## Debian 11 归档源

Debian 11 的 LTS 已于 2026-08-31 结束，默认安全源可能仍提供索引但已移除包，导致 404。
安装前需要准备可用的归档源；安装器不自动覆盖已有的 APT 源。
需要复用 Debian 11 时，可参考以下归档源：

```text
deb [check-valid-until=no] http://archive.debian.org/debian bullseye main
deb [check-valid-until=no] http://snapshot.debian.org/archive/debian-security/20260831T235959Z bullseye-security main
```

快照保留 Debian 签名校验，但不提供后续安全更新。参见 [Debian 官方仓库迁移讨论](https://lists.debian.org/debian-mirrors/2026/09/msg00001.html)。
