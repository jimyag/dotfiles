{ pkgs, ... }:
{
  services.displayManager.gdm.enable = true;
  services.desktopManager.gnome.enable = true;
  programs.firefox.enable = true;
  services.printing.enable = true;
  security.rtkit.enable = true;
  services.pulseaudio.enable = false;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };
  fonts.packages = with pkgs; [
    jetbrains-mono
    maple-mono.NL-NF-CN
    nerd-fonts.fira-code
    nerd-fonts.symbols-only
    nerd-fonts._0xproto
    noto-fonts-cjk-sans
  ];

  environment.systemPackages = with pkgs; [
    herdr
    magpie-app
    google-chrome
    snipaste
    bitwarden-desktop
    wemeet
    onlyoffice-desktopeditors
    obs-studio
    feishu
    (makeDesktopItem {
      name = "notion";
      desktopName = "Notion";
      exec = "${google-chrome}/bin/google-chrome-stable --app=https://www.notion.so/";
      icon = "google-chrome";
      categories = [ "Office" ];
    })
    wecom-community
    vscode-workstation
    plantuml-workstation
    wakatime-cli
    ruff
    ty
  ];
}
