{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    nodejs_26
    pnpm
    bun
    deno
  ];
}
