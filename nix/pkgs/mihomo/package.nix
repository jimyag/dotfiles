{
  fetchurl,
  runCommand,
  gzip,
}:
let
  version = "1.19.36";
  src = fetchurl {
    url = "https://github.com/MetaCubeX/mihomo/releases/download/v${version}/mihomo-darwin-arm64-v${version}.gz";
    hash = "sha256-Se9+6Idwk/ZFwcOyM694RkEVkfyiwCyV6WJq5VhTass=";
  };
in
runCommand "mihomo-${version}" { meta.mainProgram = "mihomo"; } ''
  mkdir -p "$out/bin"
  ${gzip}/bin/gzip -dc ${src} > "$out/bin/mihomo"
  chmod +x "$out/bin/mihomo"
''
