{ pkgs, ... }: {
  # Herdr draws the variable Noto Sans CJK at its default weight, Thin, so only the static build may
  # be installed. The NixOS defaults include the variable one; the rest of that list is repeated here.
  fonts.enableDefaultPackages = false;
  fonts.packages = with pkgs; [
    jetbrains-mono
    maple-mono.NL-NF-CN
    nerd-fonts.fira-code
    nerd-fonts.symbols-only
    nerd-fonts._0xproto
    noto-fonts-cjk-sans-static

    dejavu_fonts
    freefont_ttf
    gyre-fonts
    liberation_ttf
    unifont
    noto-fonts-cjk-serif
    noto-fonts-color-emoji
  ];
}
