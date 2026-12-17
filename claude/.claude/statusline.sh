#!/bin/bash
input=$(cat)
j() { echo "$input" | jq -r "$1 // empty"; }
cwd=$(j '.workspace.current_dir // .cwd'); model=$(j '.model.display_name'); effort=$(j '.effort.level')
used=$(j '.context_window.used_percentage'); cost=$(j '.cost.total_cost_usd')
h5=$(j '.rate_limits.five_hour.used_percentage'); h5r=$(j '.rate_limits.five_hour.resets_at')
d7=$(j '.rate_limits.seven_day.used_percentage')
# epoch -> HH:MM (BSD date on macOS, GNU date on Linux)
hm() { date -r "$1" +%H:%M 2>/dev/null || date -d "@$1" +%H:%M; }
grey() { printf ' \033[38;5;243m%s\033[0m' "$1"; }
sep() { grey '━'; }
# green < 50, yellow < 80, red >= 80
pct() { local p=${1%.*}; local c=32; [ "$p" -ge 50 ] && c=33; [ "$p" -ge 80 ] && c=31; printf '\033[%sm%s%%\033[0m' "$c" "$p"; }
out=''
[ -n "$SSH_TTY" ] && out=$(printf '\033[32m%s@%s\033[0m\033[1m:\033[0m' "$(whoami)" "$(hostname -s)")
# git: the repository (its main checkout's folder, also from inside a worktree), the folder within it,
# the branch, and whether this is a linked worktree (its git dir differs from the common one)
top=$(git -C "$cwd" --no-optional-locks rev-parse --show-toplevel 2>/dev/null)
repo=; sub=; branch=; wt=
if [ -n "$top" ]; then
  common=$(git -C "$cwd" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)
  gitdir=$(git -C "$cwd" rev-parse --path-format=absolute --git-dir 2>/dev/null)
  repo=$(basename "$(dirname "$common")")
  case "$cwd" in "$top"/*) sub=${cwd#"$top"} ;; esac  # not through a symlink
  branch=$(git -C "$cwd" --no-optional-locks branch --show-current 2>/dev/null)
  [ -z "$branch" ] && branch="detached $(git -C "$cwd" rev-parse --short HEAD 2>/dev/null)"
  if [ "$gitdir" != "$common" ]; then
    wt=🌳; [ "$(basename "$top")" != "$branch" ] && wt="🌳 $(basename "$top")"
  fi
fi
dir=${repo:-$(basename "$cwd")}
out="$out$(printf '\033[1;34m%s\033[0m' "$dir")"
[ -n "$sub" ] && out="$out$(printf '\033[38;5;243m%s\033[0m' "$sub")"
# the branch (and the worktree tag) on this line, or on a second one when long
tag=; [ -n "$branch" ] && tag=$(printf ' \033[35m%s\033[0m' "$branch")
[ -n "$wt" ] && tag="$tag$(printf ' \033[1;33m%s\033[0m' "$wt")"
max=${STATUSLINE_BRANCH_MAX:-32}
long=; [ "${#branch}" -gt "$max" ] && long=1
[ -z "$long" ] && out="$out$tag"
[ -n "$model" ] && out="$out$(grey "$model${effort:+ ($effort)}")"
[ -n "$used" ] && out="$out$(grey "$(printf 'ctx:%.0f%%' "$used")")"
if [ -n "$h5$d7" ]; then
  out="$out$(sep)"
  [ -n "$h5" ] && out="$out$(grey '5h:')$(pct "$h5")${h5r:+$(grey "→$(hm "$h5r")")}"
  [ -n "$d7" ] && out="$out$(grey '7d:')$(pct "$d7")"
fi
[ -n "$cost" ] && out="$out$(sep)$(grey "$(printf 'Cost ($%.2f)' "$cost")")"
out="${out# }"
# second line only when the branch's name was too long
[ -n "$long" ] && out="$out"$'\n'"${tag# }"
printf '%s' "$out"
