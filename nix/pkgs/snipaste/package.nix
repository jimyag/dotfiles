{
  appimageTools,
  fetchurl,
  lib,
}:
let
  # Plasma 6.5+ needs the clipboard fix missing in Snipaste 2.10.8.
  pname = "snipaste";
  version = "2.11.3";
  src = fetchurl {
    url = "https://download.snipaste.com/archives/Snipaste-${version}-x86_64.AppImage";
    hash = "sha256-6ARv8gRbZoul+sbXc9g3MTE6TwC6FxFHxvoaE4UkAzQ=";
  };
  contents = appimageTools.extract { inherit pname version src; };
in
appimageTools.wrapType2 {
  inherit pname version src;
  extraInstallCommands = ''
    install -Dm644 ${contents}/Snipaste.desktop "$out/share/applications/Snipaste.desktop"
    substituteInPlace "$out/share/applications/Snipaste.desktop" --replace-fail 'Exec=Snipaste' 'Exec=snipaste'
    cp -r ${contents}/usr/share/icons "$out/share/"
  '';
  meta = {
    mainProgram = pname;
    platforms = [ "x86_64-linux" ];
    license = lib.licenses.unfree;
  };
}
