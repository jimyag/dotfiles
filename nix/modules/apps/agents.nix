{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    codex
    claude-code
    ai-token-exporter
    magpie-app
    splitrail
    ctx7
    mcporter
  ];
}
