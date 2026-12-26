pkgs:
with pkgs;
[
  (pkgs.go-toolchain or pkgs.go)
]
++ lib.optional (pkgs ? formattag) pkgs.formattag
++ [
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
]
