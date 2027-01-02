# dotfiles

使用 Nix 和 Home Manager 管理 Bash、Starship、Git、开发工具和运维工具。公开仓库可以独立使用，无需私仓权限。

## 安装

使用启用 Flakes 的 Nix、Git 和 Python 3，以普通用户运行。服务器先预览，再选择是否切换。

```bash
bash install.sh --profile server --plan
bash install.sh --profile server
```

已有检出可直接使用 `task home:build PROFILE=server`。不带参数运行安装器会显示用法并退出。工作站的系统级操作使用单独的私仓入口。详见[安装说明](docs/installation.md)。

## Agent Skills

需要本地有 Node.js 和 `npx`，可查看或安装技能：

```bash
npx skills add jimyag/dotfiles --list
npx skills add jimyag/dotfiles --skill systematic-debugging
```

[技能目录](docs/agent-skills.md)列出技能的用途、安装方式及客户端兼容性说明。

## 目录

- [nix/](nix/README.md) 中的模块、软件包、角色和用户环境构建入口。
- [nix/home/](nix/home/) 下的用户环境模块，以及 Git、Herdr、VS Code、Neovim 和终端的原始配置，后者供调用仓库按需选取。
- [skills/](skills/) 下的独立技能和参考资料。
- [维护说明](docs/maintenance.md) 包含仓库检查和回滚方法。

第三方来源及许可证见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)，仓库许可证见 [LICENSE](LICENSE)。
