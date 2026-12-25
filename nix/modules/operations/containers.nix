{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    dive
    trivy
    qemu
  ];
}
