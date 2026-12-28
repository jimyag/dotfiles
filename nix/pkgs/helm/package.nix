{
  lib,
  stdenvNoCC,
  fetchurl,
}:
let
  targets = {
    x86_64-linux = {
      name = "linux-amd64";
      sha256 = "6cdf79e68da335e67f615c89c9ff090ff4733dbfef5ee8fd5f93ffbdd7460656";
    };
    aarch64-darwin = {
      name = "darwin-arm64";
      sha256 = "f9159afca8952e25e7fd4f9b74b07cb402b11a6c38c5366f930cfd2ef27f5462";
    };
  };
  target = targets.${stdenvNoCC.hostPlatform.system};
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "helm";
  version = "4.3.3";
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
