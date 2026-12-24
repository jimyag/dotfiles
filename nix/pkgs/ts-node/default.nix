{
  importNpmLock,
  nodejs_26,
  runCommand,
}:
let
  version = (builtins.fromJSON (builtins.readFile ./package.json)).dependencies.ts-node;
  tsModules = importNpmLock.buildNodeModules {
    npmRoot = ./.;
    nodejs = nodejs_26;
    derivationArgs = {
      pname = "ts-node-modules";
      inherit version;
    };
  };
in
runCommand "ts-node-${version}" { } ''
  mkdir -p $out/bin
  ln -s ${tsModules}/node_modules/.bin/ts-* $out/bin/
''
