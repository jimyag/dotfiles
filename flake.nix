{
  description = "Portable Home Manager profiles for dotfiles";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { nixpkgs, home-manager, ... }:
    let
      profiles = {
        base = ./nix/profiles/base.nix;
        server = ./nix/profiles/server.nix;
        developer = ./nix/profiles/developer.nix;
        desktop = ./nix/profiles/desktop.nix;
      };
      mkHome =
        {
          system,
          username,
          homeDirectory,
          profile ? "server",
        }:
        home-manager.lib.homeManagerConfiguration {
          pkgs = nixpkgs.legacyPackages.${system};
          modules = [
            profiles.${profile}
            {
              home = {
                file.".config/dotfiles/profile".text = profile;
                inherit username homeDirectory;
                stateVersion = "26.05";
              };
            }
          ];
        };
    in
    {
      lib = {
        inherit mkHome;
        mkWeTypeModule = import ./nix/modules/nixos/wetype.nix;
      };
      homeManagerModules = profiles;
      darwinModules = {
        homebrew = ./nix/modules/darwin/homebrew.nix;
        wetype = ./nix/modules/darwin/wetype.nix;
      };
    };
}
