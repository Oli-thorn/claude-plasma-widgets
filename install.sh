#!/usr/bin/env bash
# Installs the Claude Status plasmoid + Claude Code hooks.   ./install.sh [--uninstall]
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
HOOK_DST="$HOME/.local/share/claude-widget/claude-widget-hook.sh"
SETTINGS="$HOME/.claude/settings.json"
STATUS_DST="$HOME/.local/share/claude-widget/claude-usage-statusline.sh"
PLASMOID_ID="local.claudestatus"
USAGE_ID="local.claudeusage"
EVENTS=(SessionStart UserPromptSubmit PreToolUse PostToolUse Notification Stop SessionEnd)

need() { command -v "$1" >/dev/null || { echo "Missing dependency: $1" >&2; exit 1; }; }
need jq; need kpackagetool6; need flock

# Remove any of our hook entries from settings.json (keeps everything else).
strip_hooks='
  if .hooks then
    .hooks |= (with_entries(
      .value |= (map(.hooks |= map(select((.command // "") | contains("claude-widget-hook") | not)))
                 | map(select(.hooks | length > 0)))
    ) | with_entries(select(.value | length > 0)))
    | if .hooks == {} then del(.hooks) else . end
  else . end
  | if ((.statusLine.command // "") | contains("claude-usage-statusline")) then del(.statusLine) else . end'

update_settings() {   # $1 = jq filter
  mkdir -p "$(dirname "$SETTINGS")"
  [ -f "$SETTINGS" ] || echo '{}' > "$SETTINGS"
  cp "$SETTINGS" "$SETTINGS.bak-claude-widget"
  tmp=$(mktemp)
  jq "$1" "$SETTINGS" > "$tmp" && mv "$tmp" "$SETTINGS"
}

if [ "${1:-}" = "--uninstall" ]; then
  update_settings "$strip_hooks"
  kpackagetool6 -t Plasma/Applet -r "$PLASMOID_ID" 2>/dev/null || true
  kpackagetool6 -t Plasma/Applet -r "$USAGE_ID" 2>/dev/null || true
  rm -rf "$HOME/.local/share/claude-widget" "$HOME/.cache/claude-widget"
  echo "Uninstalled. (settings backup: $SETTINGS.bak-claude-widget)"
  exit 0
fi

# 1. hook script (copied to a path without spaces)
install -Dm755 "$DIR/hooks/claude-widget-hook.sh" "$HOOK_DST"
install -Dm755 "$DIR/hooks/claude-usage-statusline.sh" "$STATUS_DST"

# 2. hooks in ~/.claude/settings.json — strip old copies, then add one per event
add_hooks="$strip_hooks"
for ev in "${EVENTS[@]}"; do
  case $ev in PreToolUse|PostToolUse) m='"matcher": "*", ' ;; *) m='' ;; esac
  add_hooks+=" | .hooks.$ev += [{ $m \"hooks\": [{\"type\": \"command\", \"command\": \"$HOOK_DST\", \"timeout\": 5}] }]"
done
# The usage widget gets its data from the status line; never replace someone else's status line.
add_hooks+=" | if .statusLine == null then .statusLine = {\"type\": \"command\", \"command\": \"$STATUS_DST\"} else . end"
update_settings "$add_hooks"
if ! jq -e --arg c "$STATUS_DST" '.statusLine.command == $c' "$SETTINGS" >/dev/null; then
  echo "Note: you already have a status line, so the Claude Usage widget won't get data." >&2
  echo "      To use it, have your status line script also pipe its input to: $STATUS_DST" >&2
fi

# 3. plasmoids
install_plasmoid() {   # $1 = id, $2 = folder
  if kpackagetool6 -t Plasma/Applet -s "$1" >/dev/null 2>&1; then
    kpackagetool6 -t Plasma/Applet -u "$2"
  else
    kpackagetool6 -t Plasma/Applet -i "$2"
  fi
}
install_plasmoid "$PLASMOID_ID" "$DIR/plasmoid"
install_plasmoid "$USAGE_ID" "$DIR/usage-plasmoid"

cat <<EOF

Installed.
  • Hooks added to $SETTINGS (backup: $SETTINGS.bak-claude-widget)
  • Restart any running Claude Code sessions so they pick up the hooks.
  • Add the widget: right-click your panel → Add or Manage Widgets… → search "Claude Status" / "Claude Usage".
    (If it doesn't show up, log out/in or run: plasmashell --replace &)
EOF
