{
  lib,
  fetchurl,
  fetchzip,
  runCommand,
  buildGoModule,
  importNpmLock,
  nodejs_26,
}:
let
  # The release binaries are static Linux amd64 builds.
  binary =
    name: version: url: sha256: member:
    runCommand "${name}-${version}"
      {
        src = fetchurl { inherit url sha256; };
        meta = {
          mainProgram = name;
          platforms = [ "x86_64-linux" ];
        };
      }
      (
        if member == null then
          ''
            install -Dm755 "$src" "$out/bin/${name}"
          ''
        else
          ''
            mkdir -p "$out/bin"
            tar -xOzf "$src" ${lib.escapeShellArg member} > "$out/bin/${name}"
            chmod +x "$out/bin/${name}"
          ''
      );
in
{
  jd =
    binary "jd" "0.5.0" "https://github.com/jimyag/jd/releases/download/v0.5.0/jd_0.5.0_linux_amd64"
      "92d80671d5525268123da1534932e4e8d2312ee4eb041231557684b2ff4f5cb8"
      null;
  ripples =
    binary "ripples" "0.3.4"
      "https://github.com/jimyag/ripples/releases/download/v0.3.4/ripples_linux_amd64"
      "4e1071809923bfc4f1f475565d6682e93d8298f9de1d6d78654c780642e43365"
      null;
  lark-cli =
    binary "lark-cli" "1.0.98"
      "https://github.com/larksuite/cli/releases/download/v1.0.98/lark-cli-1.0.98-linux-amd64.tar.gz"
      "4a12dcb7a0aab25986d8bcd046cb45b08278531a9aac3a12b53cf3d94738fe80"
      "lark-cli";
  wecom-cli =
    binary "wecom-cli" "1.3.4"
      "https://registry.npmjs.org/@wecom/cli-linux-x64/-/cli-linux-x64-1.3.4.tgz"
      "d3abb09509d2f786e5dbfde40f8c8469fcdcde8b491a37a9be3a23af85875cf9"
      "package/bin/wecom-cli";
  splitrail =
    binary "splitrail" "3.13.0"
      "https://github.com/Piebald-AI/splitrail/releases/download/v3.13.0/splitrail-v3.13.0-x86_64-unknown-linux-musl.tar.gz"
      "28a070ff5c9ef30f6123fdb17b3b4796370c01f825509a883ae4a60f283c8e09"
      "splitrail-v3.13.0-x86_64-unknown-linux-musl/splitrail";
  omnidiff =
    binary "omnidiff" "0.2.0"
      "https://github.com/ivankovic/omnidiff/releases/download/v0.2.0/omnidiff-x86_64-unknown-linux-musl.tar.gz"
      "0d8dd41676963a376100b3149c3210e1c0f4f52f7a15d44bd6e90e463e8d2c1b"
      "omnidiff";
  formattag = buildGoModule rec {
    pname = "formattag";
    version = "0.0.10";
    ldflags = [ "-X main.version=v${version}" ];
    src = fetchzip {
      name = "source";
      url = "https://codeload.github.com/momaek/formattag/tar.gz/refs/tags/v${version}";
      extension = "tar.gz";
      sha256 = "1zzrzxw8pj8i9k84h4la1ra13fgpn36fmyk7nlcdbhazvlsdq70x";
    };
    vendorHash = "sha256-lXRUN/e9sDY6o3VmBVJCtVSnz1Yoa+e3bOmaNoWejus=";
  };
  angular-cli =
    let
      version =
        (builtins.fromJSON (builtins.readFile ./angular/package.json)).dependencies."@angular/cli";
      modules = importNpmLock.buildNodeModules {
        npmRoot = ./angular;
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
    '';
}
