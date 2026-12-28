{
  magpie,
  wetypex,
  extensions,
  goPkgs,
}:
final: prev:
let
  cli = final.callPackage ./pkgs/cli.nix { };
  plantuml = final.plantuml.override { jre = final.zulu27; };
in
{
  inherit (cli)
    ripples
    lark-cli
    wecom-cli
    omnidiff
    formattag
    ai-token-exporter
    ;
  codex = final.callPackage ./pkgs/codex/package.nix { };
  dae = final.callPackage ./pkgs/dae/package.nix { };
  claude-code = import ./pkgs/claude-code/package.nix { inherit (prev) claude-code; };
  go-toolchain = goPkgs.legacyPackages.${final.stdenv.hostPlatform.system}.go_1_27;
  helm4 = final.callPackage ./pkgs/helm/package.nix { };
  virtctl = final.callPackage ./pkgs/virtctl/package.nix { };
  herdr = final.callPackage ./pkgs/herdr/package.nix { };
  snipaste =
    if final.stdenv.hostPlatform.system == "x86_64-linux" then
      final.callPackage ./pkgs/snipaste/package.nix { }
    else
      prev.snipaste;
  magpie-app = (magpie.overlays.default final prev).magpie;
  wecom-community = final.callPackage ./pkgs/wecom/package.nix { };
  fcitx5-wetypex = final.callPackage ./pkgs/wetype/package.nix {
    upstream = (wetypex.overlays.default final prev).fcitx5-wetypex;
    src = wetypex.outPath;
  };
  vscode-workstation = final.callPackage ./pkgs/vscode/package.nix {
    inherit plantuml;
    marketplace = (extensions.overlays.default final prev).vscode-marketplace-release;
  };
  plantuml-workstation = plantuml;
  angular-cli = final.callPackage ./pkgs/angular/package.nix { };
  ts-node = final.callPackage ./pkgs/ts-node/package.nix { };

  # Expose only the clients, without the other frp and inetutils programs.
  frpc = final.linkFarm "frpc" { "bin/frpc" = final.lib.getExe' final.frp "frpc"; };
  telnet = final.linkFarm "telnet" { "bin/telnet" = final.lib.getExe' final.inetutils "telnet"; };
  cli-aliases = final.linkFarm "cli-aliases" {
    "bin/codediff" = final.lib.getExe cli.omnidiff;
    "bin/golangci-lint-v2" = final.lib.getExe' final.golangci-lint "golangci-lint";
  };
}
