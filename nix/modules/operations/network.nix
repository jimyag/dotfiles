{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    cloudflared
    wget
    mtr
    iperf3
    socat
    websocat
    openssl
    gnupg
    dnsutils
    httpie
    croc
    nexttrace
    telnet
    frpc
    dae
    zerotierone
    ifstat-legacy
    unbound
  ];
}
