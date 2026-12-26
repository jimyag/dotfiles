let
  shared = import ../../home/development/roles.nix;
  systemRole = _: file: { pkgs, ... }: { environment.systemPackages = import file pkgs; };
in
builtins.mapAttrs systemRole shared
// {
  cpp = ./cpp.nix;
  java = ./java.nix;
  dotnet = ./dotnet.nix;
  lua = ./lua.nix;
  typescript = ./typescript.nix;
  protobuf = ./protobuf.nix;
}
