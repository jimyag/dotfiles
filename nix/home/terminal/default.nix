{ pkgs, ... }:
{
  home.packages = import ./files.nix pkgs ++ import ./structuredData.nix pkgs;
}
