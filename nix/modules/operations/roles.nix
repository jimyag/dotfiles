{
  kubernetes = ./kubernetes.nix;
  containers = ./containers.nix;
  ci = ./ci.nix;
  network = ./network.nix;
  storage = ./storage.nix;
  monitoring = ./monitoring.nix;
}
