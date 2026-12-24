{ pkgs }:
let
  tsModules = pkgs.importNpmLock.buildNodeModules {
    npmRoot = ./.;
    nodejs = pkgs.nodejs_26;
    derivationArgs = {
      pname = "ts-node-modules";
      version = "10.9.2";
    };
  };
in
pkgs.runCommand "ts-node-10.9.2" { } ''
  mkdir -p $out/bin
  ln -s ${tsModules}/node_modules/.bin/ts-* $out/bin/
''
