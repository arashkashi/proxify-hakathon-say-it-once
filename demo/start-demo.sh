#!/bin/sh
# Sets up a fresh sample project and runs the demo:
#   - this terminal: Claude Code with Proxify; press Ctrl-] to type each next prompt
#   - a second Terminal window: the live Proxify log
# Usage: demo/start-demo.sh [demo-dir]     (default: ~/proxify-demo)
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
BUILD="$(cd "$HERE/.." && pwd)"
DEMO="${1:-$HOME/proxify-demo}"
PROJECT="$DEMO/shopfront"
export PROXIFY_HOME="$DEMO/.proxify"
export PATH="$BUILD/plugin/bin:$PATH"

# Start from zero each time (only a folder this script made).
if [ -e "$DEMO" ]; then
  [ -f "$DEMO/.proxify-demo" ] || { echo "$DEMO exists and was not made by this script" >&2; exit 1; }
  proxify stop "$PROJECT" >/dev/null 2>&1 || true
  rm -rf "$DEMO"
fi
mkdir -p "$DEMO" && touch "$DEMO/.proxify-demo"
sh "$BUILD/try-it.sh" "$PROJECT" >/dev/null

# No permission prompts for the demo's commands; other memory plugins off so only Proxify remembers.
mkdir -p "$PROJECT/.claude"
cat > "$PROJECT/.claude/settings.local.json" <<'EOF'
{
  "permissions": {
    "defaultMode": "acceptEdits",
    "allow": [
      "Bash(npm test)", "Bash(npm test:*)", "Bash(make test-db)", "Bash(make test-db:*)",
      "Bash(git status)", "Bash(git log:*)", "Bash(git diff:*)", "Bash(git branch:*)",
      "Bash(git checkout:*)", "Bash(git restore:*)", "Bash(git show:*)", "Bash(git stash:*)",
      "Bash(grep:*)", "Bash(head:*)", "Bash(tail:*)", "Bash(wc:*)", "Bash(node:*)", "Bash(npm run:*)",
      "Bash(cat:*)", "Bash(ls:*)", "Read", "Grep", "Glob"
    ]
  },
  "enabledPlugins": { "claude-mem@thedotmack": false }
}
EOF
echo ".claude/" >> "$PROJECT/.git/info/exclude"

# The live log in its own Terminal window.
osascript >/dev/null <<EOF
tell application "Terminal"
  do script "clear; export PROXIFY_HOME='$PROXIFY_HOME'; '$BUILD/plugin/bin/proxify' watch '$PROJECT'"
  set custom title of front window to "Proxify — live memory"
end tell
EOF

cd "$PROJECT"
clear
echo "Arrange the two windows side by side and start recording."
echo "Press Ctrl-] in this window to type each prompt. It waits until Claude has finished;"
echo "pressed too early it just beeps (the window title says what comes next). Press Enter to start Claude."
read _
exec python3 "$HERE/director.py" "$HERE/beats.txt" claude --plugin-dir "$BUILD/plugin" \
  --settings '{"enabledPlugins":{"claude-mem@thedotmack":false}}'
