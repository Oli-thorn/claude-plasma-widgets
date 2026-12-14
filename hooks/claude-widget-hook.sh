#!/usr/bin/env bash
# Claude Code hook -> writes per-session status to a JSON file the Plasma widget reads.
# Must be fast and must never break Claude Code: always exits 0, prints nothing.

STATE_DIR="${CLAUDE_WIDGET_DIR:-$HOME/.cache/claude-widget}"
STATE="$STATE_DIR/state.json"
mkdir -p "$STATE_DIR" 2>/dev/null || exit 0

input=$(cat)

# Find the owning `claude` process so the widget can drop sessions that died without SessionEnd.
pid=$PPID
for _ in 1 2 3 4 5 6; do
  [ "$(cat "/proc/$pid/comm" 2>/dev/null)" = claude ] && break
  pid=$(awk '{print $4}' "/proc/$pid/stat" 2>/dev/null) || break
  [ -z "$pid" ] || [ "$pid" -le 1 ] && { pid=0; break; }
done
[ "$(cat "/proc/$pid/comm" 2>/dev/null)" = claude ] || pid=0

(
  flock -w 2 9 || exit 0
  [ -s "$STATE" ] && jq -e . "$STATE" >/dev/null 2>&1 || echo '{"sessions":{}}' > "$STATE"

  new=$(jq -c --argjson in "$input" --argjson now "$(date +%s)" --argjson pid "$pid" '
    def base: (. // "" | tostring | split("/") | last);
    def clip(n): if length > n then .[0:n-1] + "…" else . end;
    def toolDetail:
      .tool_name as $t | (.tool_input // {}) as $i |
      if   $t == "Edit" or $t == "MultiEdit" or $t == "Write" then "Editing " + ($i.file_path | base)
      elif $t == "NotebookEdit" then "Editing " + ($i.notebook_path | base)
      elif $t == "Read"  then "Reading " + ($i.file_path | base)
      elif $t == "Bash"  then "Running: " + (($i.command // "") | split("\n")[0] | clip(40))
      elif $t == "Grep" or $t == "Glob" then "Searching " + (($i.pattern // "") | clip(30))
      elif $t == "WebFetch" or $t == "WebSearch" then "Browsing the web"
      elif $t == "Task" or $t == "Agent" then "Delegating to a sub-agent"
      elif $t == "TodoWrite" then "Updating the todo list"
      elif ($t | startswith("mcp__")) then "Using " + ($t | split("__")[1])
      else "Using " + $t end;
    def isTest:
      .tool_name == "Bash" and ((.tool_input.command // "") | test(
        "\\b(npm|yarn|pnpm|bun|deno|cargo|go|make|mvn|gradle|gradlew|dotnet|mix|swift)\\s+(run\\s+)?test|\\b(pytest|jest|vitest|mocha|rspec|phpunit|tox|ctest|unittest)\\b"));

    ($in.session_id // "unknown") as $sid |
    ($in.hook_event_name // "") as $ev |
    (.sessions[$sid] // {seq: 0, state: "idle", detail: "", since: $now}) as $old |

    # Returns {state, detail} or null (= no change)
    ( if   $ev == "SessionStart"     then {state: "idle", detail: ""}
      elif $ev == "UserPromptSubmit" then {state: "working", detail: ""}
      elif $ev == "PreToolUse" then
        if   $in.tool_name == "AskUserQuestion" then {state: "input", detail: "Has a question for you"}
        elif $in.tool_name == "ExitPlanMode"    then {state: "input", detail: "Plan ready for review"}
        elif ($in | isTest) then {state: "testing", detail: "Running tests"}
        else {state: "working", detail: ($in | toolDetail)} end
      elif $ev == "PostToolUse"      then {state: "working", detail: ""}
      elif $ev == "Notification" then
        ($in.notification_type // "") as $nt | ($in.message // "") as $m |
        if $nt == "idle_prompt" or ($nt == "" and ($m | test("waiting for your input"; "i"))) then null
        elif $nt == "permission_prompt" or ($m | test("permission"; "i")) then {state: "input", detail: "Needs your permission"}
        else {state: "input", detail: "Needs your input"} end
      elif $ev == "Stop" then
        if $old.bgtests then {state: "testing", detail: "Running tests"} else {state: "done", detail: ""} end
      else null end ) as $upd |

    if $ev == "SessionEnd" then del(.sessions[$sid])
    elif $upd == null then .
    else .sessions[$sid] = {
        state: $upd.state,
        detail: $upd.detail,
        seq: ($old.seq + 1),
        since: (if $old.state == $upd.state then $old.since else $now end),
        updated: $now,
        cwd: ($in.cwd // $old.cwd // ""),
        project: (($in.cwd // $old.cwd // "") | base),
        pid: (if $pid > 0 then $pid else ($old.pid // 0) end),
        message: ($in.message // ""),
        # set when tests start in the background; consumed by the next Stop
        bgtests: (if $ev == "PreToolUse" and ($in | isTest) and ($in.tool_input.run_in_background == true) then true
                  elif $ev == "Stop" then false else ($old.bgtests // false) end)
      }
    end
  ' "$STATE" 2>/dev/null) || exit 0

  # Desktop notification when a session newly needs you
  sid=$(jq -r '.session_id // "unknown"' <<<"$input")
  was=$(jq -r --arg s "$sid" '.sessions[$s].state // ""' "$STATE")
  IFS=$'\t' read -r now_state proj msg < <(jq -r --arg s "$sid" \
    '.sessions[$s] // {} | [.state // "", .project // "", (if (.message // "") != "" then .message else .detail // "" end)] | @tsv' <<<"$new")
  if [ "$now_state" = input ] && [ "$was" != input ] && [ "${CLAUDE_WIDGET_NOTIFY:-1}" != 0 ] \
     && command -v notify-send >/dev/null; then
    # 9>&- : don't let the background notifier inherit (and hold) the lock
    notify-send -a "Claude Code" -u normal -i dialog-question "Claude needs you · $proj" "$msg" >/dev/null 2>&1 9>&- &
  fi

  tmp=$(mktemp "$STATE_DIR/.state.XXXXXX") && printf '%s\n' "$new" > "$tmp" && mv -f "$tmp" "$STATE"
) 9>"$STATE_DIR/.lock"

exit 0
