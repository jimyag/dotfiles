pkgs:
with pkgs;
[
  gh
  gist
  tig
  jujutsu
  git-lfs
  git-filter-repo
  pre-commit
  glab
]
++ lib.optional (pkgs ? omnidiff) pkgs.omnidiff
++ [
  difftastic
]
