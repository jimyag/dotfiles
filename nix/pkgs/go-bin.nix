{
  lib,
  stdenvNoCC,
  fetchurl,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "go";
  version = "1.27.5";
  src = fetchurl {
    url = "https://dl.google.com/go/go${finalAttrs.version}.linux-amd64.tar.gz";
    sha256 = "174b28eaedab04ef98bf14ee72d24122d14f66fcde618c76028b61d9f88fff91";
  };
  dontUnpack = true;
  dontFixup = true;
  installPhase = ''
    mkdir -p $out
    tar -xzf $src --strip-components=1 -C $out
  '';
  meta = {
    description = "Go binary distribution";
    homepage = "https://go.dev/";
    license = lib.licenses.bsd3;
    mainProgram = "go";
    platforms = [ "x86_64-linux" ];
  };
})
