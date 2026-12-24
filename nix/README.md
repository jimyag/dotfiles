# NixOS 工作站模块

由调用方锁定 nixpkgs，当前验证目标为 NixOS 26.05 x86_64-linux。base 提供 Bash 工具、Nix 和 Chezmoi，desktop 提供 GNOME、字体和桌面应用（含 VS Code 和企业微信），development 提供开发工具。WeTypeX 的输入法和用户服务单独由 modules/wetypex.nix 配置。

在调用方的 NixOS 配置中注册一次 Overlay，再导入需要的模块。示例假设本目录位于配置旁的 nix/。

```nix
{
  nixpkgs.overlays = [ (import ./nix/overlay.nix) ];
  imports = [
    ./nix/modules/base.nix
    ./nix/modules/development.nix
  ];
}
```

也可只注册 Overlay，再用 `environment.systemPackages = [ pkgs.helm4 pkgs.virtctl ];` 选择单个包。新增软件优先复用 nixpkgs。自定义包在 pkgs/ 声明具体依赖，由 overlay.nix 通过 callPackage 注册。go-bin 和 vscode-workstation 保留独立名称，避免影响依赖原版 Go 和 VS Code 的包。

部分软件需要调用方开启非自由软件许可。WeTypeX 模块必须显式传入已同意上游许可的 licensedUser，初始化服务只对这个用户运行。禁止将运行时、账户、词库和 Wine prefix 提交到仓库。

系统不负责写入 VS Code 的用户配置。使用 Chezmoi 管理终端和编辑器偏好。
