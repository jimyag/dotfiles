{ pkgs, ... }: {
  environment.systemPackages = with pkgs; [
    gh
    gist
    tig
    jujutsu
    git-lfs
    git-filter-repo
    pre-commit
    glab
    omnidiff
    difftastic
  ];
}
