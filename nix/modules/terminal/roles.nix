{
  files = { pkgs, ... }: { environment.systemPackages = import ../../home/terminal/files.nix pkgs; };
  console = ./console.nix;
  batExtras = ./batExtras.nix;
  structuredData = { pkgs, ... }: {
    environment.systemPackages = import ../../home/terminal/structuredData.nix pkgs;
  };
}
