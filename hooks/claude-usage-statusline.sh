#!/usr/bin/env bash
# Claude Code status line -> saves 5h / weekly usage for the Claude Usage widget. Prints nothing.
# Runs on every status line redraw, so it only appends history when a number actually changed.

DIR="${CLAUDE_WIDGET_DIR:-$HOME/.cache/claude-widget}"
mkdir -p "$DIR" 2>/dev/null || exit 0

cur=$(jq -c '
  def epoch: if type == "string" then (sub("\\.[0-9]+"; "") | sub("[+]00:00$"; "Z") | fromdateiso8601) else . end;
  .rate_limits // empty
  | {h5: .five_hour.used_percentage, r5: (.five_hour.resets_at | epoch),
     d7: .seven_day.used_percentage, r7: (.seven_day.resets_at | epoch)}' 2>/dev/null) || exit 0
[ -n "$cur" ] || exit 0

{ last=$(<"$DIR/usage.last"); } 2>/dev/null
printf '%s\n' "$cur" > "$DIR/usage.last"   # mtime = "last seen", for the widget's staleness check
[ "$cur" = "$last" ] && exit 0

hist="$DIR/usage.jsonl"
printf '{"t":%s,%s\n' "$(date +%s)" "${cur#\{}" >> "$hist"
# shortcut: trims by line count, not age; 2000 changes is well over a week of normal use.
if [ "$(wc -l < "$hist")" -gt 3000 ]; then
  tmp=$(mktemp "$DIR/.usage.XXXXXX") && tail -n 2000 "$hist" > "$tmp" && mv -f "$tmp" "$hist"
fi
exit 0
