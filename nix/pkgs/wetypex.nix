{ callPackage, writeText }:
let
  rev = "c1c148fa49b56ae9dfc5a92acfd9d82759c9e9ed";
  src = builtins.fetchTarball {
    name = rev;
    url = "https://codeload.github.com/QuantYork/fcitx5-wetypex/tar.gz/${rev}";
    sha256 = "0ijxfrb27pl9n8f3p3ibcwdaq066p52pfw7i1vbdmfz30qchly8v";
  };
in
(callPackage (src + "/nix/package.nix") { inherit src; }).overrideAttrs (old: {
  passthru = (old.passthru or { }) // {
    archives = (builtins.fromJSON (builtins.readFile (src + "/data/runtime-profiles.json"))).archives;
  };
  # The fork added a closing brace just before receiveVoice().
  patches = map (
    patch:
    if baseNameOf patch == "feature-options.patch" then
      writeText "feature-options.patch" (
        builtins.replaceStrings [ "         panel(ic, ic->propertyFor(&factory_));" ] [ "     }" ] (
          builtins.readFile patch
        )
      )
    else
      patch
  ) old.patches;
})
