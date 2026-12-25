{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    zoxide
    zellij
    btop
    fastfetch
    tldr
    vim
    tmux
    nushell
    hstr
    jd
  ];
}
