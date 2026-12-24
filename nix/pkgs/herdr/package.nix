{
  stdenvNoCC,
  fetchurl,
  autoPatchelfHook,
  libxcb,
  libxkbcommon,
  stdenv,
  wayland,
  vulkan-loader,
  libX11,
  libGL,
  makeDesktopItem,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "herdr-app";
  version = "0.1.21";
  src = fetchurl {
    url = "https://releases.herdr.dev/app/${finalAttrs.version}/herdr-app-linux-x86_64.tar.gz";
    sha256 = "bcd5055b2309268cdd9e7fa4b6ddfa3e3abc5c6ffb133dcbe61cea44a4a51d35";
  };
  passthru.coreVersion = "0.1.23";
  core = fetchurl {
    url = "https://releases.herdr.dev/core/${finalAttrs.passthru.coreVersion}/herdr-core-linux-x86_64.tar.gz";
    sha256 = "c2779a183d8dae5183e08a3492b7fcb24e95d5da26386428365a884a9c02066d";
  };
  nativeBuildInputs = [ autoPatchelfHook ];
  buildInputs = [
    libxcb
    libxkbcommon
    stdenv.cc.cc.lib
  ];
  runtimeDependencies = [
    wayland
    vulkan-loader
    libX11
    libxkbcommon
    libGL
  ];
  dontStrip = true;
  installPhase = ''
    install -Dm755 herdr-app $out/bin/herdr-app
    tar -xzf $core -C $out/bin herdr-core
    chmod +x $out/bin/herdr-core
    ln -s herdr-core $out/bin/hc
    ln -s herdr-app $out/bin/herdr
    install -Dm644 herdr-app.svg $out/share/icons/hicolor/scalable/apps/herdr-app.svg
    install -Dm644 ${
      makeDesktopItem {
        name = "herdr-app";
        desktopName = "Herdr";
        exec = "herdr-app";
        icon = "herdr-app";
        categories = [
          "Development"
          "TerminalEmulator"
        ];
      }
    }/share/applications/herdr-app.desktop $out/share/applications/herdr-app.desktop
  '';
  meta.platforms = [ "x86_64-linux" ];
})
