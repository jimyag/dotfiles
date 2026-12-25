{
  lib,
  fetchurl,
  gzip,
  runCommand,
}:
let
  version = "1.19.36";
in
runCommand "mihomo-${version}"
  {
    src = fetchurl {
      url = "https://github.com/MetaCubeX/mihomo/releases/download/v${version}/mihomo-linux-amd64-v${version}.gz";
      hash = "sha256-BbPWDM/YKM5i9bcOHiTxW45M2jEuR5XYJ3XtPODA/88=";
    };
    inherit version;
    meta = {
      mainProgram = "mihomo";
      platforms = [ "x86_64-linux" ];
      license = lib.licenses.mit;
    };
  }
  ''
    mkdir -p "$out/bin"
    ${gzip}/bin/gzip -dc "$src" > "$out/bin/mihomo"
    chmod +x "$out/bin/mihomo"
    "$out/bin/mihomo" -v | grep -F 'v${version} '
  ''
