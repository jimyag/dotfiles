#!/bin/bash
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT

mkdir -p "$tmpdir/home"
zsh -f -ic '
    set -e
    source "$1/nix/home/bash/alias.sh"
    [[ "${aliases[ll]}" == eza* && "${aliases[lt]}" == eza* ]]
    [[ "${aliases[cat]:-}" != bat* && "${aliases[ls]:-}" != eza* ]]
    source "$1/nix/home/bash/functions.sh"
    mkdir -p "$2/target with spaces"
    export TMPDIR="$2"
    yazi() {
        local argument
        for argument in "$@"; do
            if [[ "$argument" == --cwd-file=* ]]; then
                print -r -- "$TEST_CWD" > "${argument#--cwd-file=}"
            fi
        done
        return "${TEST_RESULT:-0}"
    }
    TEST_CWD="$2/target with spaces"
    y
    [[ "$PWD" == "$TEST_CWD" ]]
    TEST_CWD="$2/missing"
    if y; then exit 1; fi
    [[ "$PWD" == "$2/target with spaces" ]]
    TEST_RESULT=7
    if y; then exit 1; else [[ "$?" == 7 ]]; fi
    [[ "$PWD" == "$2/target with spaces" ]]
    TEST_RESULT=0 TEST_CWD=""
    y
    [[ "$PWD" == "$2/target with spaces" ]]
    setopt nullglob
    leftovers=("$2"/yazi-cwd.*)
    (( ${#leftovers} == 0 ))
' -- "$repo_root" "$tmpdir"

HOME="$tmpdir/home" bash --noprofile --norc -c '
    set -eu
    source "$1/nix/home/bash/alias.sh"
    source "$1/nix/home/bash/functions.sh"
    alias gotest >/dev/null
    [[ $(type -t .) == builtin && $(type -t bak) == function ]]
    export TMPDIR="$2"
    yazi() { printf "%s\n" "$TMPDIR/target with spaces" > "${1#--cwd-file=}"; }
    y
    [[ "$PWD" == "$TMPDIR/target with spaces" ]]
' -- "$repo_root" "$tmpdir"

echo 'Terminal tools checks passed'
