{ pkgs, ... }:
{
  imports = [ ./base.nix ];
  home.packages =
    with pkgs;
    [
      nerd-fonts.fira-code
      nerd-fonts.symbols-only
      jetbrains-mono
    ]
    ++ lib.optionals stdenv.hostPlatform.isLinux [
      wl-clipboard
      xclip
    ];
  fonts.fontconfig.enable = pkgs.stdenv.hostPlatform.isLinux;
}
