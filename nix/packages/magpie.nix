{ pkgs }:
let
  magpieRelease = builtins.fetchTarball {
    name = "86175adb5af8f35c21f66b23b6f1e58a9c304b54";
    url = "https://codeload.github.com/yetone/magpie-releases/tar.gz/86175adb5af8f35c21f66b23b6f1e58a9c304b54";
    sha256 = "0cinz5291rpb704vgrbmlvcv9l3b0238rknpp29fwyx56mx1six4";
  };
in
pkgs.callPackage (magpieRelease + "/nix/package.nix") {
  sources = builtins.fromJSON (builtins.readFile (magpieRelease + "/nix/sources.json"));
}
