{ magpie, wetypex }:
final: prev:
let
  plantuml = final.plantuml.override { jre = final.zulu27; };
in
{
  go-bin = final.callPackage ./pkgs/go-bin.nix { };
  helm4 = final.callPackage ./pkgs/helm4.nix { };
  virtctl = final.callPackage ./pkgs/virtctl.nix { };
  herdr = final.callPackage ./pkgs/herdr.nix { };
  magpie-app = (magpie.overlays.default final prev).magpie;
  wecom-community = final.callPackage ./pkgs/wecom.nix { };
  fcitx5-wetypex = final.callPackage ./pkgs/wetypex.nix {
    upstream = (wetypex.overlays.default final prev).fcitx5-wetypex;
    src = wetypex.outPath;
  };
  vscode-workstation = final.callPackage ./pkgs/vscode.nix { inherit plantuml; };
  plantuml-workstation = plantuml;
  notion-web = final.callPackage ./pkgs/notion.nix { };
  ts-node = final.callPackage ./pkgs/ts-node { };

  # Expose only the clients, without the other frp and inetutils programs.
  frpc = final.linkFarm "frpc" { "bin/frpc" = final.lib.getExe' final.frp "frpc"; };
  telnet = final.linkFarm "telnet" { "bin/telnet" = final.lib.getExe' final.inetutils "telnet"; };
}
