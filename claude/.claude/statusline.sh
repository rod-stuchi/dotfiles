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
# long dir names (e.g. branch-named worktrees) move to a second line instead
dir=$(basename "$cwd"); max=${STATUSLINE_DIR_MAX:-32}
long=; [ "${#dir}" -gt "$max" ] && long=1
[ -z "$long" ] && out="$out$(printf '\033[1;34m%s\033[0m' "$dir")"
[ -n "$model" ] && out="$out$(grey "$model${effort:+ ($effort)}")"
[ -n "$used" ] && out="$out$(grey "$(printf 'ctx:%.0f%%' "$used")")"
if [ -n "$h5$d7" ]; then
  out="$out$(sep)"
  [ -n "$h5" ] && out="$out$(grey '5h:')$(pct "$h5")${h5r:+$(grey "→$(hm "$h5r")")}"
  [ -n "$d7" ] && out="$out$(grey '7d:')$(pct "$d7")"
fi
[ -n "$cost" ] && out="$out$(sep)$(grey "$(printf 'Cost ($%.2f)' "$cost")")"
out="${out# }"
# second line only when the name was too long: full git branch (fallback: dir name)
if [ -n "$long" ]; then
  branch=$(git -C "$cwd" --no-optional-locks branch --show-current 2>/dev/null)
  out="$out"$'\n'"$(printf '\033[35m %s\033[0m' "${branch:-$dir}")"
fi
printf '%s' "$out"
