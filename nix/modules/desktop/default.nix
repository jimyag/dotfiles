{ pkgs, ... }:
{
  programs.firefox.enable = true;
  security.rtkit.enable = true;
  services = {
    displayManager.gdm.enable = true;
    desktopManager.gnome.enable = true;
    printing.enable = true;
    pulseaudio.enable = false;
    pipewire = {
      enable = true;
      alsa = {
        enable = true;
        support32Bit = true;
      };
      pulse.enable = true;
    };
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
    google-chrome
    snipaste
    bitwarden-desktop
    obs-studio
    (makeDesktopItem {
      name = "notion";
      desktopName = "Notion";
      exec = "${google-chrome}/bin/google-chrome-stable --app=https://www.notion.so/";
      icon = "google-chrome";
      categories = [ "Office" ];
    })
    vscode-workstation
    plantuml-workstation
    wakatime-cli
  ];
}
