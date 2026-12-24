{
  importNpmLock,
  nodejs_26,
  runCommand,
}:
let
  version = (builtins.fromJSON (builtins.readFile ./package.json)).dependencies."@angular/cli";
  modules = importNpmLock.buildNodeModules {
    npmRoot = ./.;
    nodejs = nodejs_26;
    derivationArgs = {
      pname = "angular-cli-modules";
      inherit version;
    };
  };
in
runCommand "angular-cli-${version}" { } ''
  mkdir -p "$out/bin"
  ln -s ${modules}/node_modules/.bin/ng "$out/bin/ng"
''
