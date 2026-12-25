{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    feishu
    lark-cli
    wecom-cli
    wecom-community
    wemeet
    onlyoffice-desktopeditors
    telegram-desktop
  ];
}
