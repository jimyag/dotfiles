{ callPackage }:
let
  rev = "86175adb5af8f35c21f66b23b6f1e58a9c304b54";
  magpieRelease = builtins.fetchTarball {
    name = rev;
    url = "https://codeload.github.com/yetone/magpie-releases/tar.gz/${rev}";
    sha256 = "0cinz5291rpb704vgrbmlvcv9l3b0238rknpp29fwyx56mx1six4";
  };
in
callPackage (magpieRelease + "/nix/package.nix") {
  sources = builtins.fromJSON (builtins.readFile (magpieRelease + "/nix/sources.json"));
}
