# Nix 用户环境和系统模块

## 独立构建

公开 Flake 只需公开仓库。使用 Git 检出、已启用 Flakes 的 Nix 和 Task，在普通用户下运行 `task home:build PROFILE=server`。它按当前用户、主目录和平台调用 `lib.mkHome`，不激活用户代，也不改登录 Shell。`task home:diff` 试运行，`task home:switch` 激活，`task home:verify` 核对当前代和链接，`task home:rollback` 调用 Home Manager 回退上一代。每次指定相同 PROFILE，默认 server。输出路径用于检查 `home-files` 和 `home-path`。

- `base` 提供 Bash、ble.sh、Git、Starship、fzf、zoxide 和基础命令。
- `server` 加入文件处理和网络诊断工具，不配置系统服务、SSH 授权和防火墙。
- `developer` 加入构建、版本控制、Go、Node、Python、Rust、Shell 及通用脚本。
- `desktop` 在 base 上增加字体及 Linux 剪贴板工具。完整系统桌面仍由操作系统模块提供。

这些组合也可通过 `homeManagerModules` 导入。调用方提供用户、主目录和 stateVersion。多个组合共享同一个模块时由 Home Manager 去重。根目录的 `flake.lock` 用于独立构建，使用子模块的调用方可直接导入 `nix/` 内的模块并提供自己的 pkgs。

## 平台边界

`qshell`、`mihomo` 和 `wecom-reader` 只支持 macOS，不在 Overlay 中，由调用方用 `callPackage` 引入。前两个下载 Apple Silicon 发布包。`wecom-reader` 从源码构建 WeComReader.app，只读输出企业微信明文会话快照 `conv_snapshot`，包含会话内容，首次使用需要 macOS 授权。`ipip-ipdb` 是 Python 模块，用 `python3.pkgs.callPackage` 引入。

`pkgs/<软件名>/package.nix` 按软件组织。Helm 4 和 virtctl 在同一个表达式里选择 Linux x86_64 或 Darwin arm64 下载和校验值。系统模块分别使用 NixOS 和 nix-darwin 的选项。微信输入法统一称为 wetype，Linux 的 `lib.mkWeTypeModule` 使用原有 WeTypeX，macOS 可选 `darwinModules.wetype` 使用同名 Cask。已手动安装的设备不要直接重复接管。

`darwinModules.homebrew` 直接声明 Cask 和 VS Code 扩展，关闭自动清理和升级。Fira Code 和 Symbols 字体由 desktop 组合提供。

在 Apple Silicon 工作站中，可在 developer 基础上显式导入 `nix/home/development/darwin.nix`。该模块提供常用终端工具、网络及多媒体工具和开发依赖。Codex 和 Claude Code 在 Linux 与 macOS 上共用各自的版本定义，调用方需自行决定是否允许 claude-code 的许可。Herdr 的 Darwin 键位和设置使用 `home/herdr/darwin-*.json`。

## 目录和用户配置

- `roles.nix` 导出单项角色和组合角色，`profiles/workstation.nix` 选择整机默认组合。开发、运维和终端目录各自用 `roles.nix` 登记单项模块，`default.nix` 导入本组全部模块。
- 复杂软件包放在 `pkgs/<包>/package.nix`，静态 CLI 共用 `pkgs/cli.nix`。上游输入和版本由调用仓库提供。
- 将 `./nix/home` 加到 Home Manager 的 modules，可管理 Bash 入口、Git 忽略规则、Starship、通用 Shell 函数、cftunnel 和 kdebug-pod。用户和 home.stateVersion 由调用方指定。
- `home/gnome/command-keys.js` 是可选的 GNOME Shell 50 扩展源码。主机提供扩展元数据并释放 Super+C/V/A/S 后，可用这些组合键发送对应的 Ctrl 快捷键。常见独立终端和 VS Code 使用各自的原生键位。长按右 Ctrl 0.5 秒后移动鼠标选择半屏或四分之一屏，松开应用。

- `pkgs/vscode/herdr-worktree/` 是 Herdr 的 VS Code 按钮所用扩展的源码，随 `vscode-workstation` 安装。Mac 端由调用仓库打包同一份源码。

用户文件和模块按应用放在 `nix/home/`。其中 Herdr、Neovim、VS Code、Ghostty、Kitty、Hammerspoon、Gemini、`comet.json` 和 `git/config` 是原始配置，`default.nix` 不会部署它们，由调用仓库选取。不要把私钥、密码或其他秘密放入 Nix 输入。

dae 使用 daeuniverse 发布的 Linux x86_64 稳定版，版本和哈希固定在 `pkgs/dae/package.nix`。network 角色只安装命令。由具体主机选择服务方式并在 Store 外提供代理配置。

## 按需选用

在已加载本仓库 Overlay 的 NixOS 模块中，可以只装所需工具。下面的组合不引入 Java、Rust 或 GNOME。

```nix
let
  roles = import ./nix/roles.nix;
in {
  imports = with roles; [ base go python vcs kubernetes ];
}
```

| 组合 | 可单独导入的角色 |
| --- | --- |
| developer | `go`、`python`、`cpp`、`rust`、`java`、`dotnet`、`lua`、`node`、`typescript`、`protobuf`、`build`、`shell`、`vcs` |
| operations | `kubernetes`、`containers`、`ci`、`network`、`storage`、`monitoring` |
| terminal | `console`、`files`、`structuredData`、`batExtras` |
| desktop | `fonts`、`vscode` 可单选。完整角色另含 GNOME、音频、打印和桌面应用 |

需要 Node.js 和 TypeScript 时同时选择 `node` 和 `typescript`。完整 developer 还提供跨工具的兼容命令 codediff 和 golangci-lint-v2。应用在 `modules/apps/` 维护。personal 和 printing 导出接收 pkgs 的包清单，Home Manager 可直接复用。

## 系统角色

由调用方锁定 nixpkgs，当前验证目标为 NixOS 26.05 x86_64-linux。[roles.nix](roles.nix) 导出可组合的 NixOS 模块，按用途选择。工作站组合为 `roles.workstation`，包括下表前 11 个角色。工具清单以模块为准。

| 角色 | 主要用途 |
| --- | --- |
| base | Bash、Neovim、Git 和系统管理 |
| terminal | 搜索、压缩、进程查看、tmux、Nushell |
| developer | Go、Rust、Python、Node、C/C++、Java、.NET、Lua、Jujutsu |
| operations | Kubernetes、容器、备份、网络诊断和对象存储 |
| data | PostgreSQL 17、SQLite、Redis、DuckDB、MongoDB Database Tools |
| android | ADB、scrcpy、JADX |
| media | 文档、PDF、图片和音视频处理 |
| maker | Blender、OpenSCAD |
| desktop | GNOME、字体、浏览器、VS Code 和 Notion 启动项 |
| office | 飞书、企业微信、腾讯会议、ONLYOFFICE、Telegram |
| agents | Codex、Claude Code、Magpie 和 ai-token-exporter |
| personal（可选） | 微信、Typora、网易云音乐 GTK（社区客户端） |
| printing（可选） | Bambu Studio |

角色只声明所需的软件和桌面配置。数据库、Samba、DNS、代理和监控程序不会因加入清单而启动服务。Nushell 和 Vim 作为额外命令提供，不切换登录 Shell 或默认编辑器。系统的 `ifstat` 由 iproute2 提供，传统版本使用 `ifstat-legacy`。

在调用方的 Flake 中声明上游输入，提交调用方的 flake.lock。扩展、Magpie 和 WeTypeX 共用工作站的 nixpkgs。

```nix
inputs.extensions.url = "github:nix-community/nix-vscode-extensions";
inputs.extensions.inputs.nixpkgs.follows = "nixpkgs";
inputs.magpie.url = "github:yetone/magpie-releases";
inputs.magpie.inputs.nixpkgs.follows = "nixpkgs";
inputs.wetypex.url = "github:QuantYork/fcitx5-wetypex";
inputs.wetypex.inputs.nixpkgs.follows = "nixpkgs";
```

在 outputs 中取得 nixpkgs、extensions、magpie 和 wetypex 后，将下面的模块加入 nixosSystem 的 modules。示例假设本目录位于配置旁的 nix/，且 nixpkgs 已提供需要的 go_1_27。

```nix
let
  roles = import ./nix/roles.nix;
in {
  nixpkgs.overlays = [
    (import ./nix/overlay.nix {
      inherit magpie wetypex extensions;
    })
  ];
  imports = [ roles.base roles.terminal roles.developer roles.operations ];
}
```

纯运维机可以只导入 `roles.base`、`roles.terminal` 和 `roles.operations`。需要完整工作站和切片软件时使用 `imports = [ roles.workstation roles.printing ];`。桌面、办公和可选软件涉及非自由软件，请由调用方明确配置许可。go-toolchain 和 vscode-workstation 保留独立名称，避免影响其他软件的依赖。

VS Code 扩展优先复用 nixpkgs，其次使用 nix-community 的 Marketplace 正式版索引。ty 和 TypeScript Native Preview 仍固定到已经验证的版本。更新索引后用 `code --list-extensions --show-versions` 对照当前清单。

magpie-app 复用上游桌面包。fcitx5-wetypex 基于上游 Overlay，保留当前 fork 所需的补丁修正和运行时清单。更新后先检查 feature-options.patch 是否已能原样应用。

wecom-community 使用 pujx233/wecom-linux 发布包内置的 Wine，直接修补动态库路径，保留独立的 `$XDG_DATA_HOME/wecom-community` 数据目录（默认 `~/.local/share/wecom-community`）。升级时先退出企业微信。验证新版本用空的用户目录和独立图形会话，避免改变在用的 prefix。

在 x86_64 Linux 上，Overlay 使用 Snipaste 2.11.3 修复 Plasma 6.5 的图片剪贴板问题。仓库仅提供打包定义，构建时从官网下载并校验 AppImage。需要允许非自由软件。

Plasma 6 下可用 `import ./modules/desktop/hold-tiling.nix { inherit pkgs; }` 取得分屏监听命令。在活动且未锁定的桌面会话中与 xremap 一起运行，进程需要读取 xremap 虚拟键盘、访问用户会话总线，并能调用 `busctl`。单独长按右 Ctrl 半秒，移动鼠标选择半屏或四分之一屏，松开应用。中心切换最大化与还原。锁屏或退出时应停止监听进程和 xremap。

部分软件需要调用方开启非自由软件许可。WeTypeX 模块必须显式传入已同意上游许可的 licensedUser，初始化服务只对这个用户运行。禁止将运行时、账户、词库和 Wine prefix 提交到仓库。

命令行工具随对应角色安装。developer 提供 Ripples、formattag、omnidiff 和 Angular CLI，office 提供飞书和企业微信 CLI。发布包版本见 pkgs/cli.nix，Angular 依赖由 pkgs/angular/package-lock.json 固定。

Bash 入口按文件加载已安装的 ~/.profile.d 片段，不加载 Zsh 的插件和启动逻辑。系统不写入 VS Code 用户配置。
