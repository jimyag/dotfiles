{ pkgs, ... }: {
  fonts.packages = with pkgs; [
    jetbrains-mono
    maple-mono.NL-NF-CN
    nerd-fonts.fira-code
    nerd-fonts.symbols-only
    nerd-fonts._0xproto
    noto-fonts-cjk-sans
  ];
}
