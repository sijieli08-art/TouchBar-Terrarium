#!/bin/sh
# Antigravity Lifecycle Hook -> writes real-time agent state for KeepRun Touch Bar Avatar.
# Always fails open and outputs valid JSON immediately so it never slows down or blocks Antigravity.

EVENT="${1:-unknown}"
STATE_DIR="$HOME/Library/Application Support/KeepRun/avatar"
STATE_FILE="$STATE_DIR/agent_state.json"

mkdir -p "$STATE_DIR" 2>/dev/null

# Drain stdin quickly (hook payload JSON)
PAYLOAD=$(cat 2>/dev/null || true)

NOW=$(date +%s)
TOOL=""

case "$EVENT" in
  SessionStart)
    STATE="idle"
    ;;
  PreInvocation)
    STATE="thinking"
    ;;
  PostToolUse)
    STATE="working"
    ;;
  Stop)
    STATE="done"
    ;;
  *)
    STATE="idle"
    ;;
esac

# Atomic write via temp file
TMP_FILE="${STATE_FILE}.tmp.$$"
printf '{"state":"%s","event":"%s","updatedAt":%s}\n' "$STATE" "$EVENT" "$NOW" > "$TMP_FILE" 2>/dev/null && mv -f "$TMP_FILE" "$STATE_FILE" 2>/dev/null

# Emit strictly valid protojson response for Antigravity hook contract
if [ "$EVENT" = "Stop" ]; then
  printf '{"decision":"allow"}\n'
else
  printf '{}\n'
fi
exit 0
