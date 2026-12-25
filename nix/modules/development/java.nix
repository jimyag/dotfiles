{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    zulu27
  ];
}
