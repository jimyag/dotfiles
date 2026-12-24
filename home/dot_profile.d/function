
function diff_last_commit(){
  git log | head -n 1 | awk '{print $2}' | xargs git diff $1
}
function dlc(){
  diff_last_commit "$1"
}

function git_checkout_pr(){
  # 检查远程仓库是否是 GitHub
  local remote_url=$(git remote get-url upstream 2>/dev/null || git remote get-url origin 2>/dev/null)

  # 如果是 GitHub 并且有 gh 命令,使用 gh pr checkout
  if [[ $remote_url == *"github.com"* ]] && command -v gh &> /dev/null; then
    gh pr checkout $1 -b pr-$1
    return
  fi

  # 默认使用原来的方式
  git fetch upstream pull/$1/head:pr-$1 && git checkout pr-$1 && git branch --set-upstream-to=upstream/pull/$1/head pr-$1
}
alias gitpr=git_checkout_pr

function git_clean_branch(){
  git remote prune origin || return 1

  local -a branches=()
  local refs name track
  refs=$(git for-each-ref --format='%(refname:short) %(upstream:track)' refs/heads) || return
  while read -r name track; do
    [[ "$track" == "[gone]" ]] && branches+=("$name")
  done <<< "$refs"

  if (( ${#branches[@]} == 0 )); then
    echo "No gone branches found."
    return 0
  fi

  printf 'Deleting merged branches with gone upstreams:\n'
  printf '  %s\n' "${branches[@]}"
  git branch -d -- "${branches[@]}"
}

function za(){
  # Avoid using "z": zoxide commonly owns it.
  local name="${1:-${PWD##*/}}"
  if [[ -z $name ]]; then
    name="root"
  fi

  if ! command -v zellij >/dev/null 2>&1; then
    echo "zellij is not installed"
    return 1
  fi

  zellij attach --create "$name"
}

function bak(){
  if [[ -z $1 ]]; then
    echo "Usage: bak <file_name>"
    return
  fi
  local file=$1
  local bak_file="${file}.$(date +%Y%m%d%H%M%S)"
  cp -- "$file" "$bak_file" || return
  echo "Backup $file to $bak_file"
}

function gitfetch(){
  if [ -z "$1" ]; then
    # 检查是否存在 upstream 远程仓库
    git remote -v | grep -q "upstream"
    if [ $? -ne 0 ]; then
      echo "upstream 远程仓库不存在"
      return
    fi
    # 检查 upstream 是否存在 master main develop 分支
    branches=(master main develop)
    for branch in "${branches[@]}"; do
      if git branch -r | grep -q "upstream/$branch"; then
        echo "Fetching and rebasing $branch"
        git fetch upstream $branch
        git rebase upstream/$branch
        return
      fi
    done
    echo "No master, main, or develop branch found in upstream"
  else
    # 如果指定了参数，执行 fetch 指定分支
    git fetch upstream "$1"
    git rebase upstream/$1
  fi
}

function gitmerge(){
  git remote -v | grep -q "upstream"
  if [ $? -ne 0 ]; then
    echo "upstream 远程仓库不存在"
    return
  fi
  branches=(master main develop)
  for branch in "${branches[@]}"; do
    if git branch -r | grep -q "upstream/$branch"; then
      echo "Merging $branch"
      git fetch upstream $branch
      git merge upstream/$branch
      return
    fi
  done
  echo "No master, main, or develop branch found in upstream"
}

function git_push_tag(){
  if [ -z "$1" ]; then
    echo "Usage: $0 <tag_name>"
    return
  fi
  remote='origin'
  if [ -n "$2" ]; then
    remote=$2
  fi
  git push $remote $1
}

function ssh_remove_host(){
  ssh-keygen -f "$HOME/.ssh/known_hosts" -R "$1"
}

if [[ -n ${ZSH_VERSION-} ]]; then
  function ca() {
    chezmoi apply "$@" || return
    # shellcheck disable=SC1091
    source "$HOME/.zshrc"
  }

  function chezmoiu() {
    chezmoi update "$@"
  }
fi

function y() {
    local tmp cwd result
    tmp="$(mktemp -t yazi-cwd.XXXXXX)" || return
    if yazi "$@" --cwd-file="$tmp"; then
        result=0
    else
        result=$?
    fi
    if (( result == 0 )); then
        if cwd="$(command cat -- "$tmp")"; then
            if [[ -n "$cwd" && "$cwd" != "$PWD" ]]; then
                builtin cd -- "$cwd" || result=$?
            fi
        else
            result=$?
        fi
    fi
    rm -f -- "$tmp" || return
    return "$result"
}
