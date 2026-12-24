{ pkgs }:
pkgs.runCommand "go-1.27.5"
  {
    src = pkgs.fetchurl {
      url = "https://dl.google.com/go/go1.27.5.linux-amd64.tar.gz";
      sha256 = "174b28eaedab04ef98bf14ee72d24122d14f66fcde618c76028b61d9f88fff91";
    };
  }
  ''
    mkdir -p $out
    tar -xzf $src --strip-components=1 -C $out
  ''
