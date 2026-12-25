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
    mihomo
    zerotierone
    ifstat-legacy
    unbound
  ];
}
