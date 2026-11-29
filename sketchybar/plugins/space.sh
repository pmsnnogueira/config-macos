#!/bin/bash

# $NAME is "space.<aerospace-monitor-id>.<workspace>" (see items/spaces.sh).
# The real AeroSpace workspace name is namespaced per monitor (ws<N>_<sid>)
# so the same label (1-9) can exist independently on every monitor without
# colliding -- see ~/.config/aerospace/ws.sh for why.
REST="${NAME#space.}"
MONITOR_ID="${REST%%.*}"
SID="${REST#*.}"
REAL_WS="ws${MONITOR_ID}_${SID}"

update() {
  VISIBLE="$(aerospace list-workspaces --monitor "$MONITOR_ID" --visible 2>/dev/null)"
  SELECTED="false"
  WIDTH="dynamic"
  if [ "$REAL_WS" = "$VISIBLE" ]; then
    SELECTED="true"
    WIDTH="0"
  fi

  sketchybar --animate tanh 8 --set $NAME icon.highlight=$SELECTED label.width=$WIDTH
}

mouse_clicked() {
  # "workspace" alone sends a never-seen-before name to the main monitor
  # regardless of focus (confirmed by testing) -- summon-workspace after an
  # explicit focus-monitor is what actually keeps it on this pill's monitor.
  aerospace focus-monitor "$MONITOR_ID" 2>/dev/null
  aerospace summon-workspace "$REAL_WS" 2>/dev/null
}

case "$SENDER" in
  "mouse.clicked") mouse_clicked
  ;;
  *) update
  ;;
esac
