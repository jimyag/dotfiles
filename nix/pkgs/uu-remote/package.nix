{ callPackage }:
let
  src = builtins.fetchTarball {
    url = "https://codeload.github.com/VallierDev/uu-remote-linux/tar.gz/refs/tags/v0.2.97";
    sha256 = "sha256-69XI2lZP1tLD4gz4ijxszimtmfdsyWwqBUQu7W1ZgeE=";
  };
in
callPackage "${src}/packaging/nix/package.nix" { }
