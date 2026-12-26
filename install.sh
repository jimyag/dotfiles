#!/bin/bash
# 需 bash（若用 curl 安装请：curl ... | bash）
set -euo pipefail

print_usage() {
  cat <<'EOF'
dotfiles installer

Usage:
  curl -fsSL https://dotfiles.jimyag.com | bash
  curl -fsSL https://dotfiles.jimyag.com | bash -s -- --cnb

Help:
  curl -fsSL https://dotfiles.jimyag.com | bash -s -- --help

Options:
  --profile server|base|developer|desktop [--plan]  Public user profile, requires Nix.
  --private --host NAME [--profile workstation]   Restore a NixOS workstation.
  --cnb         Download jd and its release binaries (including chezmoi) from CNB.
  SET_HOSTNAME   Linux hostname.
EOF
}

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

while [ "$#" -gt 0 ]; do
  case "$1" in
    --cnb) export JD_DOWNLOAD_SOURCE=cnb ;;
    -h|--help|help) print_usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; print_usage >&2; exit 1 ;;
  esac
  shift
done
export JD_DOWNLOAD_SOURCE="${JD_DOWNLOAD_SOURCE:-github}"
case "$JD_DOWNLOAD_SOURCE" in
  github|cnb) ;;
  *) echo "Unknown download source: $JD_DOWNLOAD_SOURCE" >&2; exit 1 ;;
esac

# 必须由具备 sudo 权限的用户执行
if [ "$(id -u)" -eq 0 ]; then
  sudo() {
    if [ -n "$(type -P sudo)" ]; then
      command sudo "$@"
    else
      "$@"
    fi
  }
elif ! sudo -n true 2>/dev/null; then
  echo "此脚本需要由具备 sudo 权限的用户执行，请先执行 sudo -v 或使用 sudo 运行。" >&2
  exit 1
fi

# 环境变量说明见下方，先统一导出
export SET_HOSTNAME="${SET_HOSTNAME:-}"

# CHEZMOI_SOURCE: 本地 dotfiles 目录
# CHEZMOI_REPO: GitHub 用户名或仓库 URL
# CREATE_USER: Linux 上要创建的用户名（如 jimyag），非空则先创建用户再切到该用户执行 chezmoi
# GITHUB_USER: 将该 GitHub 用户的公钥写入对应用户 ~/.ssh/authorized_keys
# SET_HOSTNAME: Linux 上要设置的主机名（非空则执行 hostnamectl）

add_user="${CREATE_USER:-jimyag}"

# 安装 chezmoi 到当前用户的 ~/.local/bin（若尚未安装）
ensure_chezmoi() {
  if command -v chezmoi >/dev/null 2>&1; then return; fi
  local bin_dir="${HOME:?}/.local/bin"
  mkdir -p "$bin_dir"
  if ! command -v jd >/dev/null 2>&1 || ! jd --help | grep -q -- --cnb; then
    (
      tmp_script="$(mktemp)"
      trap 'rm -f "$tmp_script"' EXIT
      if command -v curl >/dev/null 2>&1; then
        curl -fsSL https://jd.jimyag.com -o "$tmp_script"
      elif command -v wget >/dev/null 2>&1; then
        wget -qO "$tmp_script" https://jd.jimyag.com
      else
        echo "To install jd, you need curl or wget." >&2
        exit 1
      fi
      INSTALL_DIR="$bin_dir" sh "$tmp_script"
    )
  fi
  jd chezmoi --method binary
}

# 执行 chezmoi init --apply（依赖 CHEZMOI_SOURCE / CHEZMOI_REPO / SCRIPT_DIR）
run_chezmoi_apply() {
  export PATH="${HOME:?}/.local/bin:$PATH"
  ensure_chezmoi
  # 避免继承到无权限工作目录（如 /root），导致 chezmoi 启动时 stat . 失败
  cd "${HOME:?}"
  if [ -n "${CHEZMOI_SOURCE:-}" ]; then
    exec chezmoi init --apply "--source=$CHEZMOI_SOURCE"
  fi
  if [ -n "${CHEZMOI_REPO:-}" ]; then
    exec chezmoi init --apply "$CHEZMOI_REPO"
  fi
  if [ -n "${SCRIPT_DIR:-}" ] && { [ -d "$SCRIPT_DIR/home" ] || [ -d "$SCRIPT_DIR/.chezmoiscripts" ]; }; then
    exec chezmoi init --apply "--source=$SCRIPT_DIR"
  fi
  exec chezmoi init --apply jimyag
}

# 创建用户并配置 SSH 公钥（仅 Linux，CREATE_USER 非空时）
create_user_and_ssh() {
  local u="$1"
  local keys_url user_home ssh_dir auth_keys keys_file

  if ! id "$u" >/dev/null 2>&1; then
    sudo useradd -m -s /bin/bash "$u"
    echo "$u ALL=(ALL) NOPASSWD: ALL" | sudo tee "/etc/sudoers.d/$u" >/dev/null
  fi

  if [ -z "${GITHUB_USER:-}" ]; then return; fi
  keys_url="https://github.com/${GITHUB_USER}.keys"
  user_home=$(getent passwd "$u" 2>/dev/null | cut -d: -f6) || user_home="/home/$u"
  ssh_dir="$user_home/.ssh"
  auth_keys="$ssh_dir/authorized_keys"
  [ ! -d "$user_home" ] && return

  keys_file="$(mktemp)"
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL "$keys_url" -o "$keys_file" || { rm -f "$keys_file"; echo "拉取 GitHub 公钥失败。" >&2; return 1; }
  elif command -v wget >/dev/null 2>&1; then
    wget -qO "$keys_file" "$keys_url" || { rm -f "$keys_file"; echo "拉取 GitHub 公钥失败。" >&2; return 1; }
  else
    rm -f "$keys_file"
    echo "需要 curl 或 wget 以拉取 GitHub 公钥。" >&2
    return 1
  fi
  if ! ssh-keygen -l -f "$keys_file" >/dev/null; then
    rm -f "$keys_file"
    echo "下载内容不是有效的 SSH 公钥。" >&2
    return 1
  fi
  sudo mkdir -p "$ssh_dir"
  sudo chmod 700 "$ssh_dir"
  if sudo test -f "$auth_keys"; then
    sudo cat "$auth_keys" >> "$keys_file"
    sort -u "$keys_file" -o "$keys_file"
  fi
  sudo install -o "$u" -g "$u" -m 0600 "$keys_file" "$auth_keys"
  sudo chown "$u:$u" "$ssh_dir"
  rm -f "$keys_file"
}

# 用户名合法：不含 /、..、空格
is_valid_username() {
  case "$1" in
    */*|*..*|*' '*|'') return 1 ;;
    *) return 0 ;;
  esac
}

set_system_hostname() {
  if [ -z "${SET_HOSTNAME:-}" ] || [ "$(uname)" != "Linux" ]; then return; fi
  if ! command -v hostnamectl >/dev/null 2>&1; then return; fi

  sudo hostnamectl hostname "$SET_HOSTNAME"
}

# 当前脚本目录（用于本地仓库自动探测）
SCRIPT_DIR="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]:-$0}")" && pwd -P)"

# --- 主流程 ---
if [ "$(uname -s)" = "Linux" ] && command -v apt-get >/dev/null 2>&1; then
  sudo apt-get update
  sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends ca-certificates curl git sudo
fi
set_system_hostname

if [ -n "${CREATE_USER:-}" ] && [ "$(uname)" = "Linux" ] && is_valid_username "$add_user"; then
  create_user_and_ssh "$add_user"
  target_home=$(getent passwd "$add_user" 2>/dev/null | cut -d: -f6) || target_home="/home/$add_user"
  exec sudo -u "$add_user" env \
    HOME="$target_home" USER="$add_user" LOGNAME="$add_user" \
    SET_HOSTNAME="$SET_HOSTNAME" CHEZMOI_SOURCE="${CHEZMOI_SOURCE:-}" CHEZMOI_REPO="${CHEZMOI_REPO:-}" SCRIPT_DIR="$SCRIPT_DIR" \
    GITHUB_TOKEN="${GITHUB_TOKEN:-}" JD_DOWNLOAD_SOURCE="$JD_DOWNLOAD_SOURCE" \
    bash -s << DECLARE_AND_RUN
set -euo pipefail
$(declare -f ensure_chezmoi run_chezmoi_apply)
run_chezmoi_apply
DECLARE_AND_RUN
fi

if [ -n "${CREATE_USER:-}" ] && [ "$(uname)" = "Linux" ] && ! is_valid_username "$add_user"; then
  echo "CREATE_USER 含非法字符或为空，跳过创建用户。" >&2
fi

# 不创建用户：在当前用户下执行
run_chezmoi_apply
