{ pkgs, ... }:
{
  imports = [
    ../home/bash
    ../home/git
    ../home/starship
  ];
  home.packages = with pkgs; [
    bashInteractive
    git
    starship
    fzf
    zoxide
    neovim
    htop
  ];
  home.sessionVariables.EDITOR = "nvim";
  programs.home-manager.enable = true;
  programs.man.enable = false;
  manual.manpages.enable = false;
}
