#!/bin/bash
set -euo pipefail

print_usage() {
  cat <<'EOF'
Usage:
  bash install.sh --profile server|base|developer|desktop [--plan]
  bash install.sh --private [--host NAME] [--profile workstation]
Use a normal user with Nix installed. Set WORKSTATION_REV to pin a repository commit.
EOF
}

case "${1:-}" in
  --help|-h|help) print_usage; exit 0 ;;
  "") print_usage >&2; exit 2 ;;
esac

if [[ ${1:-} == --profile ]]; then
  [[ $EUID != 0 ]] || { echo "Run as your normal user." >&2; exit 1; }
  profile=${2:?missing profile}
  case "$profile" in server|base|developer|desktop) ;; *) print_usage >&2; exit 2 ;; esac
  action=switch
  if [[ $# == 3 && $3 == --plan ]]; then action=diff
  elif [[ $# != 2 ]]; then print_usage >&2; exit 2; fi
  command -v nix >/dev/null || { echo "Install Nix first." >&2; exit 1; }
  export profile action WORKSTATION_REV
  public_home() {
    set -euo pipefail
    repo="$HOME/src/github.com/jimyag/dotfiles"
    url=https://github.com/jimyag/dotfiles.git
    [[ -z ${WORKSTATION_REV:-} || $WORKSTATION_REV =~ ^[0-9a-f]{40}$ ]] || exit 2
    if [[ ! -e "$repo" && ! -L "$repo" ]]; then
      git clone "$url" "$repo"
      if [[ -n ${WORKSTATION_REV:-} ]]; then git -C "$repo" checkout --detach "$WORKSTATION_REV"; fi
    fi
    cd "$repo"
    [[ $(pwd -P) == "$repo" && $(git rev-parse --show-toplevel) == "$repo" ]] || exit 1
    case $(git remote get-url origin) in
      "$url"|git@github.com:jimyag/dotfiles.git) ;;
      *) echo "Unexpected public repository" >&2; exit 1 ;;
    esac
    [[ -z ${WORKSTATION_REV:-} || $(git rev-parse HEAD) == "$WORKSTATION_REV" ]] || exit 1
    [[ -z $(git status --porcelain) ]] || { echo "Review local changes first." >&2; exit 1; }
    exec python3 -B nix/home/manage.py "$action" --profile "$profile"
  }
  if command -v git >/dev/null && command -v python3 >/dev/null; then public_home; fi
  exec nix --extra-experimental-features 'nix-command flakes' shell nixpkgs#git nixpkgs#python3 \
    -c bash -c "$(declare -f public_home); public_home"
fi

if [[ $(uname -s) == Linux && -r /etc/os-release ]] && grep -Eq '^ID="?nixos"?$' /etc/os-release; then
  case "${1:-}" in
    --help|-h|help) print_usage; exit 0 ;;
    --private) shift ;;
    *) print_usage >&2; exit 2 ;;
  esac
  [[ $EUID != 0 ]] || { echo "Run as your normal user." >&2; exit 1; }
  host=$(hostname)
  profile=workstation
  while (($#)); do
    case "$1" in
      --host) host=${2:?missing host} ;;
      --profile) profile=${2:?missing profile} ;;
      *) print_usage >&2; exit 2 ;;
    esac
    shift 2
  done
  [[ $host =~ ^[a-z0-9][a-z0-9-]{0,62}$ && $profile == workstation ]] || exit 2
  # A pipe may contain the rest of this installer. Read interactive prompts from the terminal.
  export host profile WORKSTATION_REV
  exec nix-shell -p git gh go-task python3 nixfmt openssh --run 'bash -euo pipefail -s' <<'BOOT'
  original_umask=$(umask)
  umask 077
  repo=$HOME/src/github.com/jimyag/p-dotfiles
  url=https://github.com/jimyag/p-dotfiles.git
  [[ $(realpath -m "$repo") == "$repo" && ! -L $repo ]] || exit 2
  [[ -z ${WORKSTATION_REV:-} || $WORKSTATION_REV =~ ^[0-9a-f]{40}$ ]] || exit 2
  if [[ ! -d $repo/.git ]]; then
    [[ ! -e $repo && ! -L $repo ]] || { echo "Source already exists: $repo" >&2; exit 1; }
    gh auth status --hostname github.com >/dev/null 2>&1 ||
      gh auth login --hostname github.com --git-protocol https --web </dev/tty
    git -c 'credential.helper=!gh auth git-credential' clone --filter=blob:none --no-checkout "$url" "$repo"
  fi
  cd "$repo"
  [[ $(pwd -P) == "$repo" && $(stat -c %a .) == 700 ]] || { echo "Expected a private checkout at $repo (0700)" >&2; exit 1; }
  case $(git remote get-url origin) in
    "$url"|git@github.com:jimyag/p-dotfiles.git) ;;
    *) echo "Unexpected repository in $repo" >&2; exit 1 ;;
  esac
  if [[ ! -e Taskfile.yml && ! -e home && ! -e nix && ! -e .git/index ]]; then
    git config --local credential.https://github.com.helper '!gh auth git-credential'
    git config --local submodule.public_dotfiles.url https://github.com/jimyag/dotfiles.git
    revision=${WORKSTATION_REV:-HEAD}
    git show "$revision:scripts/nixos-sparse" | git sparse-checkout set --no-cone --stdin
    git checkout "$revision"
  else
    [[ -z ${WORKSTATION_REV:-} || $(git rev-parse HEAD) == "$WORKSTATION_REV" ]] || exit 1
    git diff --quiet HEAD -- scripts/nixos-sparse public_dotfiles || { echo 'Review sparse checkout or submodule changes first' >&2; exit 1; }
    if [[ ! -f nix/profiles/private.json && $(git config --bool core.sparseCheckout) == true ]]; then
      git show HEAD:scripts/nixos-sparse | git sparse-checkout set --no-cone --stdin
    fi
  fi
  [[ -f Taskfile.yml ]] || { echo "Incomplete workstation checkout: $repo" >&2; exit 1; }
  git -c submodule.public_dotfiles.url=https://github.com/jimyag/dotfiles.git submodule update --init --checkout public_dotfiles
  if [[ -f nix/profiles/private.json && $(git config --bool core.sparseCheckout) == true ]]; then
    python3 -B -m cli.hosts "$host" --apply
  fi
  umask "$original_umask"
  exec task init HOST="$host" PROFILE="$profile" </dev/tty
BOOT
fi

print_usage >&2
exit 2
