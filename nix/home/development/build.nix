pkgs:
with pkgs;
[
  go-task
  gnumake
  cmake
  ninja
  pkg-config
  mise
  reflex
  tokei
]
++ lib.optional (pkgs ? ripples) pkgs.ripples
++ [
  autocorrect
]
