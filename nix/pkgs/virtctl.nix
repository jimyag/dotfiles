{
  lib,
  stdenvNoCC,
  fetchurl,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "virtctl";
  version = "1.10.0";
  src = fetchurl {
    url = "https://github.com/kubevirt/kubevirt/releases/download/v${finalAttrs.version}/virtctl-v${finalAttrs.version}-linux-amd64";
    sha256 = "a46a344917e7131c5bdebcc186804b16127b9b6606525e39beacfbb9e326e737";
  };
  dontUnpack = true;
  dontFixup = true;
  installPhase = ''
    install -Dm755 $src $out/bin/virtctl
  '';
  meta = {
    description = "KubeVirt command-line client";
    homepage = "https://kubevirt.io/";
    license = lib.licenses.asl20;
    mainProgram = "virtctl";
    platforms = [ "x86_64-linux" ];
  };
})
