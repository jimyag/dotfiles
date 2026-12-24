{ licensedUser }:
{ pkgs, ... }:

let
  rev = "c1c148fa49b56ae9dfc5a92acfd9d82759c9e9ed";
  src = builtins.fetchTarball {
    name = rev;
    url = "https://codeload.github.com/QuantYork/fcitx5-wetypex/tar.gz/${rev}";
    sha256 = "0ijxfrb27pl9n8f3p3ibcwdaq066p52pfw7i1vbdmfz30qchly8v";
  };
  # The fork added a closing brace just before receiveVoice().
  wetypex = (pkgs.callPackage (src + "/nix/package.nix") { inherit src; }).overrideAttrs (old: {
    patches = map (
      patch:
      if baseNameOf patch == "feature-options.patch" then
        pkgs.writeText "feature-options.patch" (
          builtins.replaceStrings [ "         panel(ic, ic->propertyFor(&factory_));" ] [ "     }" ] (
            builtins.readFile patch
          )
        )
      else
        patch
    ) old.patches;
  });
  archives = (builtins.fromJSON (builtins.readFile (src + "/data/runtime-profiles.json"))).archives;
  archiveLink =
    archive:
    let
      zip = pkgs.fetchurl { inherit (archive) url sha256; };
    in
    "ln -s ${zip} \"$RUNTIME_DIRECTORY/${archive.sha256}.zip\"";
in
{
  environment.systemPackages = [ pkgs.gnomeExtensions.kimpanel ];
  programs.dconf.profiles.user.databases = [
    {
      settings."org/gnome/shell".enabled-extensions = [ pkgs.gnomeExtensions.kimpanel.extensionUuid ];
    }
  ];

  # Keep Qt 6's module list consistent with QT_IM_MODULE.
  environment.sessionVariables.QT_IM_MODULES = "fcitx";
  i18n.inputMethod = {
    enable = true;
    type = "fcitx5";
    fcitx5 = {
      addons = [ wetypex ];
      settings.inputMethod = {
        "Groups/0" = {
          Name = "Default";
          "Default Layout" = "us";
          DefaultIM = "wetypex";
        };
        "Groups/0/Items/0".Name = "keyboard-us";
        "Groups/0/Items/1".Name = "wetypex";
        GroupOrder."0" = "Default";
      };
    };
  };

  # Only initialize the licensed runtime for this user. Keep dictionaries outside the Nix store.
  systemd.user.services.wetypex-setup = {
    description = "Initialize WeTypeX runtime";
    wantedBy = [ "graphical-session-pre.target" ];
    before = [ "graphical-session-pre.target" ];
    unitConfig = {
      ConditionUser = licensedUser;
      ConditionPathExists = "!%h/.local/share/fcitx5-wetypex/runtime";
    };
    serviceConfig = {
      Type = "oneshot";
      RuntimeDirectory = "wetypex-setup";
      RuntimeDirectoryMode = "0700";
    };
    script = ''
      ${archiveLink archives.legacy}
      ${archiveLink archives."official-3.0.3.697-1b07a07fc240"}
      export WETYPE_RUNTIME_CACHE="$RUNTIME_DIRECTORY"
      ${wetypex}/bin/fcitx5-wetypex-setup --update --accept-upstream-license
    '';
  };
}
