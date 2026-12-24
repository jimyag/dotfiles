{
  home.file = {
    ".bashrc".source = ./files/bashrc;
    ".bash_profile".source = ./files/bash_profile;
    ".gitignore".source = ./files/gitignore;
    ".config/starship.toml".source = ./files/starship.toml;
    ".profile.d/alias".source = ./files/alias.sh;
    ".profile.d/function".source = ./files/functions.sh;
    ".profile.d/git-worktree-helper".source = ./files/git-worktree.sh;
    ".local/bin/cftunnel" = {
      source = ./files/cftunnel;
      executable = true;
    };
    ".local/bin/kdebug-pod" = {
      source = ./files/kdebug-pod;
      executable = true;
    };
  };
}
