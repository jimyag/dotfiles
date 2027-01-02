{ fetchurl, runCommand }:
runCommand "qshell-2.19.13"
  {
    src = fetchurl {
      url = "https://github.com/qiniu/qshell/releases/download/v2.19.13/qshell-v2.19.13-darwin-arm64.tar.gz";
      sha256 = "3a2b39e7bf49131634dae86ff29502e14a22ce60b92ef7906db36e9d23e4a460";
    };
    meta.platforms = [ "aarch64-darwin" ];
  }
  ''
    mkdir -p "$out/bin"
    tar -xOzf "$src" qshell > "$out/bin/qshell"
    chmod 755 "$out/bin/qshell"
  ''
