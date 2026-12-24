# Each role is a NixOS module. Imports are additive and do not start the packaged daemons.
rec {
  base = ./modules/base.nix;
  desktop = ./modules/desktop.nix;
  developer = ./modules/development.nix;

  terminal = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      ripgrep
      fd
      jq
      yq-go
      bat
      eza
      tree
      zoxide
      zellij
      yazi
      btop
      fastfetch
      tldr
      _7zz
      vim
      tmux
      nushell
      hstr
      jid
      jd
      lsof
      file
      zip
      unzip
      progress
      bat-extras.batdiff
      bat-extras.batgrep
      bat-extras.batman
      bat-extras.batpipe
      bat-extras.batwatch
      bat-extras.prettybat
    ];
  };

  operations = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      kubectl
      helm4
      kind
      kubebuilder
      kubernetes-controller-tools
      virtctl
      act
      actionlint
      dive
      trivy
      chart-testing
      rclone
      restic
      cloudflared
      wget
      mtr
      iperf3
      socat
      websocat
      openssl
      gnupg
      dnsutils
      httpie
      croc
      nexttrace
      pv
      smartmontools
      etcd
      qemu
      telnet
      frpc
      mihomo
      prometheus-node-exporter
      zerotierone
      ifstat-legacy
      s3cmd
      samba
      unbound
    ];
  };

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
    ];
  };

  printing = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      bambu-studio
    ];
  };

  workstation = {
    imports = [
      base
      terminal
      developer
      operations
      data
      android
      media
      maker
      desktop
      office
      agents
    ];
  };
}
