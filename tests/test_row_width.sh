#!/usr/bin/env bash
# The Row Width Budget snippet must use the width Claude Code passes in COLUMNS.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SNIPPET="$(awk '/^## Row Width Budget/{s=1} s && /^```bash/{p=1; next} p && /^```/{exit} p' \
  "$ROOT/plugins/claude-statusline/references/modules.md")"
[ -n "$SNIPPET" ] || { echo "FAIL: snippet not found" >&2; exit 1; }

width() {  # width <COLUMNS> [CLAUDE_STATUSLINE_WIDTH]
  env COLUMNS="$1" CLAUDE_STATUSLINE_WIDTH="${2:-}" SNIPPET="$SNIPPET" bash -c '
    DIRTY_PLAIN=""; MODEL_LABEL="m"; COST_FMT="c"; PROJ_NAME="proj"; GIT_NAME="main"
    eval "$SNIPPET"
    echo "$STATUS_COLS"'
}
check() { [ "$2" = "$3" ] || { echo "FAIL: $1: expected $3, got $2" >&2; exit 1; }; }

check "width comes from COLUMNS" "$(width 213)" 213
check "manual override still wins" "$(width 213 131)" 131
echo "PASS"
