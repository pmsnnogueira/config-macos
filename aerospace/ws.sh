#!/bin/bash
# Per-monitor workspace helper: AeroSpace workspace names are global, so
# "1" can only live on one monitor at a time. To let every monitor have its
# own independent 1-9 (same label, no collisions), the real workspace name
# is namespaced per monitor: ws<monitor-id>_<n>.
#
# usage: ws.sh focus <n>   -- focus workspace <n> on the currently focused monitor
#        ws.sh move <n>    -- move the focused window to workspace <n> on the
#                              currently focused monitor

MONITOR_ID="$(aerospace list-monitors --focused --format '%{monitor-id}')"
TARGET="ws${MONITOR_ID}_$2"

# Confirmed by testing: a brand-new workspace name, created via plain
# "workspace", always lands on the MAIN monitor regardless of which one is
# actually focused. "summon-workspace" (after an explicit focus-monitor)
# reliably creates/keeps it on the right one instead.
aerospace focus-monitor "$MONITOR_ID" 2>/dev/null

case "$1" in
  # Known AeroSpace/macOS bug (nikitabobko/AeroSpace#101, #229): when the
  # same app has windows on different monitors, macOS's focus API sometimes
  # raises the OTHER window of that app instead of the one just requested.
  # Confirmed community workaround: re-issuing the focus call fixes it, so
  # we always summon twice -- the first call does the actual switch, the
  # second corrects any wrong-window focus macOS introduced.
  focus)
    aerospace summon-workspace "$TARGET" 2>/dev/null
    aerospace summon-workspace "$TARGET" 2>/dev/null
    ;;
  move)  aerospace move-node-to-workspace "$TARGET" 2>/dev/null ;;
esac
