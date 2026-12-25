{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    bat-extras.batdiff
    bat-extras.batgrep
    bat-extras.batman
    bat-extras.batpipe
    bat-extras.batwatch
    bat-extras.prettybat
  ];
}
