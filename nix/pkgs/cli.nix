{
  lib,
  stdenvNoCC,
  fetchurl,
  fetchzip,
  runCommand,
  buildGoModule,
}:
let
  system = stdenvNoCC.hostPlatform.system;
  binary =
    name: version: url: sha256: member:
    runCommand "${name}-${version}"
      {
        src = fetchurl { inherit url sha256; };
        meta = {
          mainProgram = name;
          platforms = [ system ];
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
  releases = {
    x86_64-linux = {
      ai-token-exporter =
        binary "ai-token-exporter" "0.2.1"
          "https://github.com/jimyag/ai-token-exporter/releases/download/v0.2.1/ai-token-exporter_linux_amd64.tar.gz"
          "160440d965e3db24ff2b6567c6fe8fb5a78db21c39c35bb455da05b098514232"
          "ai-token-exporter";
      ripples =
        binary "ripples" "0.3.4"
          "https://github.com/jimyag/ripples/releases/download/v0.3.4/ripples_linux_amd64"
          "4e1071809923bfc4f1f475565d6682e93d8298f9de1d6d78654c780642e43365"
          null;
      lark-cli =
        binary "lark-cli" "1.0.102"
          "https://github.com/larksuite/cli/releases/download/v1.0.102/lark-cli-1.0.102-linux-amd64.tar.gz"
          "4cc1d7b6b9c24421ee6a4e16341928640e3d007251b55437c0070e4d53b3d28a"
          "lark-cli";
      wecom-cli =
        binary "wecom-cli" "1.3.6"
          "https://registry.npmjs.org/@wecom/cli-linux-x64/-/cli-linux-x64-1.3.6.tgz"
          "4c895275b054ae876b38424956b288325d2f5c5e375c7329afc07bde358ddbb8"
          "package/bin/wecom-cli";
      omnidiff =
        binary "omnidiff" "0.8.0"
          "https://github.com/ivankovic/omnidiff/releases/download/v0.8.0/omnidiff-x86_64-unknown-linux-musl.tar.gz"
          "02f5324ddb146b1ac9500df268095765b6a69b293a2e053920725705ccbf8843"
          "omnidiff";
    };
    aarch64-darwin = {
      lark-cli =
        binary "lark-cli" "1.0.102"
          "https://github.com/larksuite/cli/releases/download/v1.0.102/lark-cli-1.0.102-darwin-arm64.tar.gz"
          "617b9463383cf9b66ec45f5c9b14c4b5a159481083b7e081cc9e38ce2e5e61e9"
          "lark-cli";
      ripples =
        binary "ripples" "0.3.4"
          "https://github.com/jimyag/ripples/releases/download/v0.3.4/ripples_darwin_arm64"
          "21bc83356b1e81aed696ccee1c0d99d942cb025704d52df5ccb3749772a8d7e3"
          null;
      grok =
        binary "grok" "1.0.62" "https://x.ai/cli/grok-1.0.62-macos-aarch64"
          "ec434e831afdcfce87780f2815fd732b1df8a4a8de96a491716ad75d13605a4e"
          null;
      herdr =
        binary "herdr" "0.9.5"
          "https://github.com/herdrdev/herdr/releases/download/v0.9.5/herdr-macos-aarch64"
          "fb77c2232a05a8035421382c894392f4174e4e38a18e48af3dd0290157c3a7e2"
          null;
      askshell =
        binary "askshell" "0.0.1"
          "https://github.com/jimyag/askshell/releases/download/v0.0.1/askshell_darwin_arm64"
          "3dd6102a5c63cea900ee160b550826f30b91635f34d45b09e61a45e8d2f9e44c"
          null;
      codewhale =
        binary "codewhale" "0.10.1"
          "https://github.com/codewhale-hq/Codewhale/releases/download/v0.10.1/codewhale-macos-arm64"
          "e50fdb7dfbb39d7c01eb63175da01bc40f16fb958e01cbcbef03220460302654"
          null;
      mcporter =
        binary "mcporter" "0.15.0"
          "https://github.com/openclaw/mcporter/releases/download/v0.15.0/mcporter_0.15.0_darwin_arm64.tar.gz"
          "5627dd960d4c057225e99bbadbf324bf5778ff53c8b2e28c2557a6eca9cbd9f4"
          "mcporter";
      is =
        binary "is" "0.0.4"
          "https://github.com/microsoft/inshellisense/releases/download/0.0.4/microsoft-inshellisense-darwin-arm64-0.0.4.tgz"
          "91e13ed5f8e3a247833dcf3bff5a6180b357e75f9e828626b7bd600735f8c6a2"
          "package/inshellisense-darwin-arm64";
      splitrail =
        binary "splitrail" "3.13.0"
          "https://github.com/Piebald-AI/splitrail/releases/download/v3.13.0/splitrail-v3.13.0-aarch64-apple-darwin.tar.gz"
          "90615e14e6a83101e73edc5efe613ad989a9533a9586fdeccefd68a332a3023e"
          "splitrail-v3.13.0-aarch64-apple-darwin/splitrail";
      copilot =
        binary "copilot" "1.0.100"
          "https://github.com/github/copilot-cli/releases/download/v1.0.100/copilot-darwin-arm64.tar.gz"
          "4af0815e798158641bdd8e76e622fee0975e24ef91c5f0daf9ada4d9e0eac5a0"
          "copilot";
      frpc =
        binary "frpc" "0.69.1"
          "https://github.com/fatedier/frp/releases/download/v0.69.1/frp_0.69.1_darwin_arm64.tar.gz"
          "310012e2f1dcf3cdde2605d29b95340b686c94d1680a23711d58efeffc02f64e"
          "frp_0.69.1_darwin_arm64/frpc";
      ai-token-exporter =
        binary "ai-token-exporter" "0.2.1"
          "https://github.com/jimyag/ai-token-exporter/releases/download/v0.2.1/ai-token-exporter_darwin_arm64.tar.gz"
          "b6e8ae75ab14b2a6f58095889ae4d876c079f5841f5c5fc5fdf5e70416f4abb8"
          "ai-token-exporter";
    };
  };
in
(releases.${system} or { })
// {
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
}
