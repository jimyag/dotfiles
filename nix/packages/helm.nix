{ pkgs }:
pkgs.runCommand "helm-4.3.1"
  {
    src = pkgs.fetchurl {
      url = "https://get.helm.sh/helm-v4.3.1-linux-amd64.tar.gz";
      sha256 = "0403a88ae20913d11b10a2467b50087721fea7581736da6b9d3992f5357fe54b";
    };
  }
  ''
    mkdir -p $out/bin
    tar -xzf $src --strip-components=1 -C $out/bin linux-amd64/helm
  ''
