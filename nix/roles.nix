# Each role is a NixOS module. Imports are additive and do not start the packaged daemons.
{
  base = ./modules/base.nix;
  desktop = ./modules/desktop;
  developer = ./modules/development;

  terminal = ./modules/terminal;
  operations = ./modules/operations;

  data = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      duckdb
      postgresql_17
      redis
      sqlite
      mongodb-tools
    ];
  };

  android = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      android-tools
      scrcpy
      jadx
    ];
  };

  media = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      ffmpeg
      hugo
      pandoc
      graphviz
      imagemagick
      poppler-utils
      resvg
      yt-dlp
      doctoc
      libwebp
      libavif
      libjxl
    ];
  };

  maker = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      openscad
      blender
    ];
  };

  office = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      feishu
      lark-cli
      wecom-cli
      wecom-community
      wemeet
      onlyoffice-desktopeditors
      telegram-desktop
    ];
  };

  agents = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      codex
      claude-code
      magpie-app
      splitrail
      ctx7
      mcporter
    ];
  };

  personal = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      wechat
      typora
      netease-cloud-music-gtk
    ];
  };

  printing = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      bambu-studio
    ];
  };

  workstation = ./profiles/workstation.nix;
}
