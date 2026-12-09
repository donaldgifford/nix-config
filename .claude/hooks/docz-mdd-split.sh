#!/bin/sh
# Open a Markdown doc with mddog (`mdd`) in a Rex split beside this pane.
#
#   docz-mdd-split.sh FILE.md    open FILE.md
#   docz-mdd-split.sh            Claude Code PostToolUse hook: read the hook's
#                                JSON on stdin and open the doc that a
#                                `docz create` command just made
#
# One viewer pane per Claude pane: opening another doc replaces the last one.
# Does nothing outside Rex or when mdd is missing, and never fails the hook.

[ -n "$REX_BLOCK" ] || exit 0
command -v rex >/dev/null 2>&1 || exit 0
# Full path: `rex run` gives the command the login environment (so $EDITOR is
# set) but its PATH has no mise tools on it.
mdd="$HOME/.local/share/mise/shims/mdd"
[ -x "$mdd" ] || exit 0

if [ $# -ge 1 ]; then
  file=$1
else
  # Hook mode. Take the path from docz's `--format json` output, or from its
  # plain "Created INVESTIGATION: <path>" line.
  file=$(python3 -c '
import json, os, re, sys
try:
    d = json.load(sys.stdin)
except Exception:
    sys.exit(0)
if not re.search(r"\bdocz\s+create\b", (d.get("tool_input") or {}).get("command") or ""):
    sys.exit(0)
r = d.get("tool_response")
out = r if isinstance(r, str) else (r or {}).get("stdout") or json.dumps(r or {})
m = re.search(r"\"path\"\s*:\s*\"([^\"]+\.md)\"", out) or re.search(r"Created\b[^\n]*?(\S+\.md)", out)
if m:
    print(os.path.normpath(os.path.join(d.get("cwd") or ".", m.group(1))))
' 2>/dev/null)
fi

[ -n "$file" ] && [ -f "$file" ] || exit 0

state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/docz-mdd"
mkdir -p "$state_dir" || exit 0
state="$state_dir/$(printf '%s' "$REX_BLOCK" | tr -c 'A-Za-z0-9' '_')"

# Close the viewer this pane opened before, if it is still there.
if [ -s "$state" ]; then
  rex block close "$(cat "$state")" >/dev/null 2>&1
fi

new=$(rex run -b "$REX_BLOCK" --split=right --focus=false -- "$mdd" "$file" 2>/dev/null | grep -o 'block:[0-9a-f-]*' | head -1)
[ -n "$new" ] && printf '%s\n' "$new" > "$state"
exit 0
