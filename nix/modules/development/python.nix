{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    uv
    ruff
    ty
    # The 26.05 Docutils parser fails on the Python 3.12 manual.
    (builtins.removeAttrs python312 [ "doc" ])
  ];
}
