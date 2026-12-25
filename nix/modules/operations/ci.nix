{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    act
    actionlint
  ];
}
