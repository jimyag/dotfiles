{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    kubectl
    helm4
    kind
    kubebuilder
    kubernetes-controller-tools
    virtctl
    chart-testing
    etcd
  ];
}
