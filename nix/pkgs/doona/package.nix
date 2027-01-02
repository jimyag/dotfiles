{
  lib,
  stdenvNoCC,
  fetchurl,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "doona";
  version = "0.1.0-rc.10";
  src = fetchurl {
    url = "https://github.com/Zakkaus/doona/releases/download/v${finalAttrs.version}/doona-${finalAttrs.version}.tar.gz";
    hash = "sha256-kkfISHSLAPbZY9mk9RksMXrbFSxS/d33WX9YnYn6TOI=";
  };
  dontUnpack = true;
  installPhase = ''
    mkdir -p "$out/share/doona"
    tar -xzf "$src" -C "$out/share/doona"
    test -f "$out/share/doona/index.html"
  '';
  meta = {
    description = "Web UI for the dae native API";
    homepage = "https://github.com/Zakkaus/doona";
    license = lib.licenses.agpl3Only;
    platforms = lib.platforms.linux;
  };
})
