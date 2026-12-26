{ lib, ... }:
let
  entries = import ./brew-entries.nix { inherit lib; };
in
{
  homebrew = {
    enable = true;
    onActivation = {
      autoUpdate = false;
      upgrade = false;
      cleanup = "none";
    };
    # The desktop profile provides these fonts on both platforms.
    casks = lib.subtractLists [ "font-fira-code-nerd-font" "font-symbols-only-nerd-font" ] (
      entries "cask" ./Brewfile
    );
    vscode = entries "vscode" ./Brewfile;
  };
}
