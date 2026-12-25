{ pkgs, ... }: {
  imports = builtins.attrValues (import ./roles.nix);
  # This compatibility package links both omnidiff and golangci-lint.
  environment.systemPackages = [ pkgs.cli-aliases ];
}
