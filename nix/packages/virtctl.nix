{ pkgs }:
pkgs.runCommand "virtctl-1.10.0"
  {
    src = pkgs.fetchurl {
      url = "https://github.com/kubevirt/kubevirt/releases/download/v1.10.0/virtctl-v1.10.0-linux-amd64";
      sha256 = "a46a344917e7131c5bdebcc186804b16127b9b6606525e39beacfbb9e326e737";
    };
  }
  ''
    install -Dm755 $src $out/bin/virtctl
  ''
