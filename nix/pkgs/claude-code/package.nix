{ claude-code }:
(claude-code.override {
  manifest = {
    version = "2.1.358";
    platforms = {
      linux-x64.checksum = "b4867406bbf4053e627d466a46dde08b509962e4f0cd240deefc08ed440617d5";
      darwin-arm64.checksum = "82c0947e258f28cc8531d6d37fb367f06f2731c9bc06368a54038250c34b8d89";
    };
  };
}).overrideAttrs
  (old: {
    # With only the system store, macOS fails to verify api.anthropic.com. Trust both, as Claude does
    # by default.
    installPhase =
      builtins.replaceStrings
        [ "CLAUDE_CODE_CERT_STORE system" ]
        [ "CLAUDE_CODE_CERT_STORE bundled,system" ]
        old.installPhase;
  })
