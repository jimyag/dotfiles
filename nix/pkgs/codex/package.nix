{
  lib,
  stdenvNoCC,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  installShellFiles,
  ripgrep,
  bubblewrap,
  versionCheckHook,
}:
let
  releases = {
    x86_64-linux = {
      platform = "linux-x64";
      vendor = "x86_64-unknown-linux-musl";
      hash = "sha256-I3zkcwZlklxNSdhw2vOiZgWiT9xgmHq8k5xHCFq0RXE=";
    };
    aarch64-darwin = {
      platform = "darwin-arm64";
      vendor = "aarch64-apple-darwin";
      hash = "sha256-0aztoTINXvlb5VnZd0Xl08kDSYk3fwhA76O9azxcDpQ=";
    };
  };
  release = releases.${stdenvNoCC.hostPlatform.system};
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "codex";
  version = "0.180.0";
  src = fetchurl {
    url = "https://registry.npmjs.org/@openai/codex/-/codex-${finalAttrs.version}-${release.platform}.tgz";
    inherit (release) hash;
  };
  nativeBuildInputs = lib.optional stdenvNoCC.hostPlatform.isLinux autoPatchelfHook ++ [
    makeWrapper
    installShellFiles
  ];
  dontStrip = true;
  installPhase = ''
    runHook preInstall
    # The daemon checks that the manifest entrypoint is the running executable.
    mkdir -p "$out/libexec"
    cp -r vendor/${release.vendor} "$out/libexec/codex"
    makeWrapper "$out/libexec/codex/bin/codex" "$out/bin/codex" --prefix PATH : ${
      lib.makeBinPath ([ ripgrep ] ++ lib.optional stdenvNoCC.hostPlatform.isLinux bubblewrap)
    }
    ln -s ../libexec/codex/bin/codex-code-mode-host "$out/bin/codex-code-mode-host"
    installShellCompletion --cmd codex \
      --bash <($out/bin/codex completion bash) \
      --fish <($out/bin/codex completion fish) \
      --zsh <($out/bin/codex completion zsh)
    runHook postInstall
  '';
  doInstallCheck = true;
  nativeInstallCheckInputs = [ versionCheckHook ];
  meta = {
    mainProgram = "codex";
    platforms = builtins.attrNames releases;
    license = lib.licenses.asl20;
  };
})
