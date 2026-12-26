{
  lib,
  stdenvNoCC,
  fetchurl,
}:
let
  targets = {
    x86_64-linux = {
      name = "linux-amd64";
      sha256 = "a46a344917e7131c5bdebcc186804b16127b9b6606525e39beacfbb9e326e737";
    };
    aarch64-darwin = {
      name = "darwin-arm64";
      sha256 = "1b740833a3c688843e21cd6edf29c7a31bb67b15848bc55b35e3d70fbb12a2f7";
    };
  };
  target = targets.${stdenvNoCC.hostPlatform.system};
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "virtctl";
  version = "1.10.0";
  src = fetchurl {
    url = "https://github.com/kubevirt/kubevirt/releases/download/v${finalAttrs.version}/virtctl-v${finalAttrs.version}-${target.name}";
    inherit (target) sha256;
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
    platforms = builtins.attrNames targets;
  };
})
