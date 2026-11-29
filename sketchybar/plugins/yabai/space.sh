#!/bin/bash

# $NAME is "space.<yabai-display-index>.<sid>" (see ../../items/yabai/spaces.sh).
# Unlike AeroSpace, yabai space indices are global/mission-control
# numbers, not per-display -- SID (1-9, the pill's own label) has to be
# resolved to "the SIDth space belonging to this display" every time.
REST="${NAME#space.}"
DISPLAY_IDX="${REST%%.*}"
SID="${REST#*.}"

update() {
  SPACE_JSON="$(yabai -m query --spaces --display "$DISPLAY_IDX" 2>/dev/null)"
  HAS_FOCUS="$(echo "$SPACE_JSON" | jq -r ".[$(($SID - 1))][\"has-focus\"]" 2>/dev/null)"

  SELECTED="false"
  WIDTH="dynamic"
  if [ "$HAS_FOCUS" = "true" ]; then
    SELECTED="true"
    WIDTH="0"
  fi

  sketchybar --animate tanh 8 --set $NAME icon.highlight=$SELECTED label.width=$WIDTH
}

mouse_clicked() {
  TARGET_INDEX="$(yabai -m query --spaces --display "$DISPLAY_IDX" 2>/dev/null | jq -r ".[$(($SID - 1))].index")"
  [ -z "$TARGET_INDEX" ] && return
  [ "$TARGET_INDEX" = "null" ] && return
  yabai -m space --focus "$TARGET_INDEX" 2>/dev/null
}

case "$SENDER" in
  "mouse.clicked") mouse_clicked
  ;;
  *) update
  ;;
esac
