{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    codex
    claude-code
    ai-token-exporter
    askshell
    codex-quota-keeper
    magpie-app
    splitrail
    ctx7
    mcporter
  ];
}
