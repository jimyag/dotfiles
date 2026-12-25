{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    codex
    claude-code
    magpie-app
    splitrail
    ctx7
    mcporter
  ];
}
