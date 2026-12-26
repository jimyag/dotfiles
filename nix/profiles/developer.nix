{ pkgs, ... }:
{
  imports = [
    ./base.nix
    ../home/bin
    ../home/terminal
  ];
  home.packages = pkgs.lib.concatMap (file: import file pkgs) (
    builtins.attrValues (import ../home/development/roles.nix)
  );
}
