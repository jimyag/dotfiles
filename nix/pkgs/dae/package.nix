{
  lib,
  stdenvNoCC,
  fetchurl,
  xz,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "dae";
  version = "2.1.3";
  src = fetchurl {
    url = "https://github.com/daeuniverse/dae/releases/download/v${finalAttrs.version}/dae-linux-x86_64.tar.xz";
    hash = "sha256-c54iVyyp6hTBCQyIrSxUBU78wj1rNB67tXawQHI4L1w=";
  };
  nativeBuildInputs = [ xz ];
  dontUnpack = true;
  dontStrip = true;
  installPhase = ''
    tar -xJf "$src"
    cp -r usr "$out"
    substituteInPlace "$out/lib/systemd/system/dae.service" \
      --replace-fail /usr/bin/dae "$out/bin/dae"
    "$out/bin/dae" --version | grep -F 'v${finalAttrs.version}'
  '';
  meta = {
    mainProgram = "dae";
    platforms = [ "x86_64-linux" ];
    license = lib.licenses.agpl3Only;
  };
})
