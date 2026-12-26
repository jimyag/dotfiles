{ pkgs, ... }:
{
  imports = [
    ./base.nix
    ../home/terminal
  ];
  home.packages = with pkgs; [
    curl
    wget
    mtr
    iperf3
    socat
    dnsutils
    tmux
    rsync
  ];
}
