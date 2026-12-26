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
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "codex";
  version = "0.180.0";
  src = fetchurl {
    url = "https://registry.npmjs.org/@openai/codex/-/codex-${finalAttrs.version}-linux-x64.tgz";
    hash = "sha256-I3zkcwZlklxNSdhw2vOiZgWiT9xgmHq8k5xHCFq0RXE=";
  };
  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
    installShellFiles
  ];
  dontStrip = true;
  installPhase = ''
    runHook preInstall
    # Keep the vendor layout for the code-mode and voice helpers.
    mkdir -p "$out"
    cp -r vendor/x86_64-unknown-linux-musl/. "$out/"
    installShellCompletion --cmd codex \
      --bash <($out/bin/codex completion bash) \
      --fish <($out/bin/codex completion fish) \
      --zsh <($out/bin/codex completion zsh)
    runHook postInstall
  '';
  postFixup = ''
    wrapProgram "$out/bin/codex" --prefix PATH : ${
      lib.makeBinPath [
        ripgrep
        bubblewrap
      ]
    }
  '';
  doInstallCheck = true;
  nativeInstallCheckInputs = [ versionCheckHook ];
  meta = {
    mainProgram = "codex";
    platforms = [ "x86_64-linux" ];
    license = lib.licenses.asl20;
  };
})
