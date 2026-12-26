# 安装

## 公开服务器用户环境

已安装 Nix 的 Debian 或 Ubuntu 上，以目标用户运行已审阅的 `bash install.sh --profile server --plan` 预览。去掉 `--plan` 后才激活。通过 `WORKSTATION_REV` 指定公开仓库的完整提交号。脚本首次检出到 `~/src/github.com/jimyag/dotfiles`，已有检出保持在当前提交，有改动或提交号不匹配时停止。也可以在公开仓库执行下面的命令。

```bash
task diff PROFILE=server
task switch PROFILE=server
task verify PROFILE=server
task rollback
```

`base`、`developer` 和 `desktop` 也可单独选择。该入口不需要私仓或 sudo，不运行系统安装脚本，不改 sshd、防火墙和登录 Shell。切换前先处理与已有 Bash 文件的冲突。回滚需要已有的上一代，首次接管保留原配置。不带参数会退出并显示用法。以 Nix 提供 Git 和 Python 时，需启用 Flakes。



## NixOS

私有工作站需要先安装基础系统，使用普通用户、sudo、nix-shell 和已配置的 nixpkgs。先核对安装脚本的来源和版本，并将 WORKSTATION_REV 设为经过审核的私仓完整提交号。

```bash
bash install.sh --private --host "$(hostname -s)" --profile workstation
```

安装器通过 GitHub 设备授权拉取私仓，按 Git 子模块指针检出公共配置，再根据设备授权选择文件。系统和用户环境的恢复、许可、验证与回滚由私仓管理。不要在普通 VPS 上使用私仓入口。

## macOS

仅用户环境可以用公开 Flake 的 `lib.mkHome`。使用 nix-darwin 的设备由调用仓库引入 `darwinModules.homebrew`，应用及 VS Code 扩展在 `nix/modules/darwin/homebrew.nix` 声明。
