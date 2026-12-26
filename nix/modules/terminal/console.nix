{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    zoxide
    btop
    fastfetch
    tldr
    vim
    tmux
    nushell
    hstr
  ];
}
