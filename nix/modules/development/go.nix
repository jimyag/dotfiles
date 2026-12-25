{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    go-toolchain
    formattag
    gopls
    delve
    gofumpt
    gotools
    go-tools
    golangci-lint
    goreleaser
    gomodifytags
    gotests
    impl
    mockgen
    ginkgo
  ];
}
