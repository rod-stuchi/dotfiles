#!/bin/bash
input=$(cat)
j() { echo "$input" | jq -r "$1 // empty"; }
cwd=$(j '.workspace.current_dir // .cwd'); model=$(j '.model.display_name'); effort=$(j '.effort.level')
used=$(j '.context_window.used_percentage'); cost=$(j '.cost.total_cost_usd')
h5=$(j '.rate_limits.five_hour.used_percentage'); h5r=$(j '.rate_limits.five_hour.resets_at')
d7=$(j '.rate_limits.seven_day.used_percentage')
# epoch -> HH:MM (BSD date on macOS, GNU date on Linux)
hm() { date -r "$1" +%H:%M 2>/dev/null || date -d "@$1" +%H:%M; }
grey() { printf '\033[38;5;243m%s\033[0m' "$1"; }
# green < 50, yellow < 80, red >= 80
pct() { local p=${1%.*}; local c=32; [ "$p" -ge 50 ] && c=33; [ "$p" -ge 80 ] && c=31; printf '\033[%sm%s%%\033[0m' "$c" "$p"; }
# columns a string takes: no color codes, one per UTF-8 character, two for 4-byte ones (emoji)
shopt -s extglob
width() {
  local LC_ALL=C s=${1//$'\033['*([0-9;])m/}
  s=${s//[$'\x80'-$'\xbf']/}
  local e=${s//[^$'\xf0'-$'\xf4']/}
  echo $(( ${#s} + ${#e} ))
}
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
# the pieces of the line, each with what joins it to the one before: a space, or ━ between groups
segs=(); joins=()
add() { joins+=("$1"); segs+=("$2"); }
sep=" $(grey '━') "
first=; [ -n "$SSH_TTY" ] && first=$(printf '\033[32m%s@%s\033[0m\033[1m:\033[0m' "$(whoami)" "$(hostname -s)")
first="$first$(printf '\033[1;34m%s\033[0m' "${repo:-$(basename "$cwd")}")"
[ -n "$sub" ] && first="$first$(grey "$sub")"
add '' "$first"
[ -n "$branch" ] && add ' ' "$(printf '\033[35m%s\033[0m' "$branch")"
[ -n "$wt" ] && add ' ' "$(printf '\033[1;33m%s\033[0m' "$wt")"
[ -n "$model" ] && add ' ' "$(grey "$model${effort:+ ($effort)}")"
[ -n "$used" ] && add ' ' "$(grey "$(printf 'ctx:%.0f%%' "$used")")"
j=$sep
[ -n "$h5" ] && add "$j" "$(grey '5h:')$(pct "$h5")${h5r:+ $(grey "→$(hm "$h5r")")}" && j=' '
[ -n "$d7" ] && add "$j" "$(grey '7d:')$(pct "$d7")"
[ -n "$cost" ] && add "$sep" "$(grey "$(printf 'Cost ($%.2f)' "$cost")")"
# lay the pieces out in lines that fit the window ($COLUMNS), less Claude Code's padding
# (STATUSLINE_MARGIN); a piece that starts a line drops its join. No $COLUMNS: one line
max=$(( ${COLUMNS:-0} - ${STATUSLINE_MARGIN:-4} )); [ "${COLUMNS:-0}" -gt 0 ] || max=100000
out=; n=0
for i in "${!segs[@]}"; do
  w=$(width "${segs[$i]}"); jw=$(width "${joins[$i]}")
  if [ "$i" -eq 0 ]; then out=${segs[$i]}; n=$w
  elif [ $((n + jw + w)) -le "$max" ]; then out="$out${joins[$i]}${segs[$i]}"; n=$((n + jw + w))
  else out="$out"$'\n'"${segs[$i]}"; n=$w
  fi
done
printf '%s' "$out"
