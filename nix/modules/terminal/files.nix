{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    ripgrep
    fd
    bat
    eza
    tree
    yazi
    lsof
    file
    _7zz
    zip
    unzip
    progress
  ];
}
