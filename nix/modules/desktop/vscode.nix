{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    vscode-workstation
    plantuml-workstation
    wakatime-cli
  ];
}
