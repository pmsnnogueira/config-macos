#!/bin/bash
# Per-monitor-relative workspace helper for yabai -- mirrors
# ~/.config/aerospace/ws.sh's interface so cmd+N keeps the same muscle
# memory on both backends. yabai's own space indices are GLOBAL and
# sequential across every display (display 1 might own spaces 1-3,
# display 2 spaces 4-6, ...) -- there's no native "space N of THIS
# display" selector, so "cmd+1 = the 1st space of the focused display"
# has to be resolved to its real mission-control index here.
#
# usage: ws.sh focus <n>   -- focus the Nth space of the focused display
#        ws.sh move <n>    -- move the focused window to the Nth space
#                              of the focused display

DISPLAY_IDX="$(yabai -m query --displays --display | jq -r '.index')"
TARGET_INDEX="$(yabai -m query --spaces --display "$DISPLAY_IDX" | jq -r ".[$(($2 - 1))].index")"

[ -z "$TARGET_INDEX" ] && exit 0
[ "$TARGET_INDEX" = "null" ] && exit 0

case "$1" in
  focus) yabai -m space --focus "$TARGET_INDEX" 2>/dev/null ;;
  move)
    WIN_ID="$(yabai -m query --windows --window 2>/dev/null | jq -r '.id')"
    yabai -m window --space "$TARGET_INDEX" 2>/dev/null
    # The scripting-addition move path (needed on this macOS build --
    # see space_manager.c's patched bridge check) relocates the window
    # but never triggers yabai's own BSP relayout, so it's left with the
    # frame/split it had on its OLD space -- e.g. a lone window on an
    # otherwise-empty new space still renders at "half width" because it
    # keeps its previous second_child slot. A float toggle forces yabai
    # to recompute the frame fresh.
    if [ -n "$WIN_ID" ] && [ "$WIN_ID" != "null" ]; then
      yabai -m window "$WIN_ID" --toggle float 2>/dev/null
      yabai -m window "$WIN_ID" --toggle float 2>/dev/null
    fi
    ;;
esac
