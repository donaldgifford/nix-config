#!/usr/bin/env bash
# short-path [DIR]: a short form of DIR (default: $PWD) for the starship
# prompt and the Claude Code status line.
#
# $HOME becomes ~ and every parent directory is cut to its first character
# (a dot directory keeps its dot: ".claude" -> ".c"). These stay whole: the
# last directory, the repository's own directory, and a linked worktree's
# directory, so the repo and the worktree are always readable:
#
#   ~/code/nix-config                              -> ~/c/nix-config
#   ~/code/nix-config/home/common                  -> ~/c/nix-config/h/common
#   ~/code/nix-config/.claude/worktrees/foo        -> ~/c/nix-config/.c/w/foo
#   ~/code/nix-config/.claude/worktrees/foo/home/x -> ~/c/nix-config/.c/w/foo/h/x
#   ~/Downloads/some/dir   (no repo)               -> ~/D/s/dir
#
# The repo directory is the parent of git's common dir, which is the main
# checkout for a linked worktree. One `git` call; prints the path, no newline.

dir="${1:-$PWD}"

# Main checkout root and this checkout's root (the same unless in a linked
# worktree). Both empty outside a repo; the first also for bare repos.
repo="" top=""
if info=$(git -C "$dir" rev-parse --path-format=absolute --git-common-dir --show-toplevel 2>/dev/null); then
  common="${info%%$'\n'*}"
  top="${info#*$'\n'}"
  case "$common" in
  */.git) repo="${common%/.git}" ;;
  esac
fi

tilde() { # /Users/me/x -> ~/x
  # shellcheck disable=SC2088 # a literal ~ is the point
  case "$1" in
  "$HOME") printf '~' ;;
  "$HOME"/*) printf '~/%s' "${1#"$HOME"/}" ;;
  *) printf '%s' "$1" ;;
  esac
}

# Index, among the path's components, of directory $1 if DIR is inside it.
keep_at() {
  local -a a
  [ -n "$1" ] || return 0
  case "$dir/" in
  "$1"/*)
    IFS=/ read -r -a a <<<"$(tilde "$1")"
    printf '%s' "$((${#a[@]} - 1))"
    ;;
  esac
}
keep_repo=$(keep_at "$repo")
keep_top=$(keep_at "$top")

IFS=/ read -r -a parts <<<"$(tilde "$dir")"
n=${#parts[@]}
out=""
for ((i = 0; i < n; i++)); do
  part="${parts[i]}"
  if [ "$i" -eq $((n - 1)) ] || [ "$i" = "$keep_repo" ] || [ "$i" = "$keep_top" ] || [ "$part" = "~" ]; then
    seg="$part"
  else
    case "$part" in
    "") seg="" ;; # leading "/" of an absolute path
    .*) seg="${part:0:2}" ;;
    *) seg="${part:0:1}" ;;
    esac
  fi
  if [ "$i" -gt 0 ]; then out+="/"; fi
  out+="$seg"
done
[ -n "$out" ] || out="/"
printf '%s' "$out"
