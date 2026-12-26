{
  lib,
  stdenvNoCC,
  fetchurl,
}:
let
  targets = {
    x86_64-linux = {
      name = "linux-amd64";
      sha256 = "0403a88ae20913d11b10a2467b50087721fea7581736da6b9d3992f5357fe54b";
    };
    aarch64-darwin = {
      name = "darwin-arm64";
      sha256 = "6b4e61c8cd27d99e5a801e63ff25dd5c70b36875c2cd659d3e9ce6b76fc23198";
    };
  };
  target = targets.${stdenvNoCC.hostPlatform.system};
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "helm";
  version = "4.3.1";
  src = fetchurl {
    url = "https://get.helm.sh/helm-v${finalAttrs.version}-${target.name}.tar.gz";
    inherit (target) sha256;
  };
  dontUnpack = true;
  dontFixup = true;
  installPhase = ''
    mkdir -p $out/bin
    tar -xzf $src --strip-components=1 -C $out/bin ${target.name}/helm
  '';
  meta = {
    description = "Kubernetes package manager";
    homepage = "https://helm.sh/";
    license = lib.licenses.asl20;
    mainProgram = "helm";
    platforms = builtins.attrNames targets;
  };
})
