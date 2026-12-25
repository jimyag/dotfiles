{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    jq
    yq-go
    jid
  ];
}
