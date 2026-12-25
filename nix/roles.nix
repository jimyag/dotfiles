# Individual modules and their standard combinations.
(import ./modules/development/roles.nix)
// (import ./modules/operations/roles.nix)
// (import ./modules/terminal/roles.nix)
// {
  base = ./modules/base.nix;
  desktop = ./modules/desktop;
  fonts = ./modules/desktop/fonts.nix;
  vscode = ./modules/desktop/vscode.nix;
  developer = ./modules/development;
  terminal = ./modules/terminal;
  operations = ./modules/operations;
  data = ./modules/apps/data.nix;
  android = ./modules/apps/android.nix;
  media = ./modules/apps/media.nix;
  maker = ./modules/apps/maker.nix;
  office = ./modules/apps/office.nix;
  agents = ./modules/apps/agents.nix;
  personal = { pkgs, ... }: { environment.systemPackages = import ./modules/apps/personal.nix pkgs; };
  printing = { pkgs, ... }: { environment.systemPackages = import ./modules/apps/printing.nix pkgs; };
  workstation = ./profiles/workstation.nix;
}
