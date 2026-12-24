# NixOS 工作站模块

由调用方锁定 nixpkgs，当前验证目标为 NixOS 26.05 x86_64-linux。base 提供 Bash 工具、Nix 和 Chezmoi，desktop 提供 GNOME、字体和桌面应用（含 VS Code 和企业微信），development 提供开发工具。WeTypeX 的输入法和用户服务单独由 modules/wetypex.nix 配置。

在调用方的 Flake 中声明上游输入，提交调用方的 flake.lock。扩展、Magpie 和 WeTypeX 共用工作站的 nixpkgs。

```nix
inputs.extensions.url = "github:nix-community/nix-vscode-extensions";
inputs.extensions.inputs.nixpkgs.follows = "nixpkgs";
inputs.magpie.url = "github:yetone/magpie-releases";
inputs.magpie.inputs.nixpkgs.follows = "nixpkgs";
inputs.wetypex.url = "github:QuantYork/fcitx5-wetypex";
inputs.wetypex.inputs.nixpkgs.follows = "nixpkgs";
```

在 outputs 中取得 nixpkgs、extensions、magpie 和 wetypex 后，将下面的模块加入 nixosSystem 的 modules。示例假设本目录位于配置旁的 nix/，且 nixpkgs 已提供需要的 go_1_27。需要单独固定工具链时，把 goPkgs 指向相应的 Nixpkgs 输入。

```nix
{
  nixpkgs.overlays = [
    (import ./nix/overlay.nix {
      inherit magpie wetypex extensions;
      goPkgs = nixpkgs;
    })
  ];
  imports = [
    ./nix/modules/base.nix
    ./nix/modules/development.nix
  ];
}
```

也可只注册 Overlay，再用 `environment.systemPackages = [ pkgs.helm4 pkgs.virtctl ];` 选择单个包。go-toolchain 和 vscode-workstation 保留独立名称，避免影响其他软件的依赖。Notion 的 Chrome 启动项由 desktop 模块创建。

VS Code 扩展优先复用 nixpkgs，其次使用 nix-community 的 Marketplace 正式版索引。ty 和 TypeScript Native Preview 仍固定到已经验证的版本。更新索引后用 `code --list-extensions --show-versions` 对照当前清单。

magpie-app 复用上游桌面包。fcitx5-wetypex 基于上游 Overlay，保留当前 fork 所需的补丁修正和运行时清单。更新后先检查 feature-options.patch 是否已能原样应用。

wecom-community 使用 pujx233/wecom-linux 发布包内置的 Wine，直接修补动态库路径，保留独立的 `$XDG_DATA_HOME/wecom-community` 数据目录（默认 `~/.local/share/wecom-community`）。升级时先退出企业微信。验证新版本用空的用户目录和独立图形会话，避免改变在用的 prefix。

部分软件需要调用方开启非自由软件许可。WeTypeX 模块必须显式传入已同意上游许可的 licensedUser，初始化服务只对这个用户运行。禁止将运行时、账户、词库和 Wine prefix 提交到仓库。

系统不负责写入 VS Code 的用户配置。使用 Chezmoi 管理终端和编辑器偏好。
