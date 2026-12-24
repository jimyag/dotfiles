{ pkgs, ... }: {
  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];
  environment.systemPackages = with pkgs; [
    neovim
    htop
    git
    starship
    blesh
    fzf
    chezmoi
    nixfmt
  ];
  environment.sessionVariables.EDITOR = "nvim";
}
