# NixOS 工作站模块

由调用方锁定 nixpkgs，当前验证目标为 NixOS 26.05 x86_64-linux。base 提供 Bash 工具、Nix 和 Chezmoi，desktop 提供 GNOME、字体和桌面应用，development 提供开发工具。按需导入 vscode、wecom 和 wetypex。软件及版本以 modules 和 packages 的声明为准。

部分软件需要调用方开启非自由软件许可。WeTypeX 模块必须显式传入已同意上游许可的 licensedUser，初始化服务只对这个用户运行。禁止将运行时、账户、词库和 Wine prefix 提交到仓库。

系统不负责写入 VS Code 的用户配置。使用 Chezmoi 管理终端和编辑器偏好。
