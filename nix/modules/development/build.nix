{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    go-task
    gnumake
    cmake
    ninja
    pkg-config
    mise
    reflex
    tokei
    ripples
    autocorrect
  ];
}
