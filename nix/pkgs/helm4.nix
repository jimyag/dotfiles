{
  lib,
  stdenvNoCC,
  fetchurl,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "helm";
  version = "4.3.1";
  src = fetchurl {
    url = "https://get.helm.sh/helm-v${finalAttrs.version}-linux-amd64.tar.gz";
    sha256 = "0403a88ae20913d11b10a2467b50087721fea7581736da6b9d3992f5357fe54b";
  };
  dontUnpack = true;
  dontFixup = true;
  installPhase = ''
    mkdir -p $out/bin
    tar -xzf $src --strip-components=1 -C $out/bin linux-amd64/helm
  '';
  meta = {
    description = "Kubernetes package manager";
    homepage = "https://helm.sh/";
    license = lib.licenses.asl20;
    mainProgram = "helm";
    platforms = [ "x86_64-linux" ];
  };
})
