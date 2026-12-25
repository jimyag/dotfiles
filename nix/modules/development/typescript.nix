{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    typescript
    typescript-language-server
    ts-node
    angular-cli
  ];
}
