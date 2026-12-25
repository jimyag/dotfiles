{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    smartmontools
    prometheus-node-exporter
  ];
}
