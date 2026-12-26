{ config, pkgs, ... }:
{
  home.file = {
    ".bashrc".text = "_ble_path=${pkgs.blesh}/share/blesh/ble.sh\n" + builtins.readFile ./bashrc;
    ".bash_profile".text = ''
      if [[ -r "${config.home.profileDirectory}/etc/profile.d/hm-session-vars.sh" ]]; then
        source "${config.home.profileDirectory}/etc/profile.d/hm-session-vars.sh"
      fi
    ''
    + builtins.readFile ./bash_profile;
    ".profile.d/alias".source = ./alias.sh;
    ".profile.d/function".source = ./functions.sh;
    ".profile.d/git-worktree-helper".source = ./git-worktree.sh;
  };
}
