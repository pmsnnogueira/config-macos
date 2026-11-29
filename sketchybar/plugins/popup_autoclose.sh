#!/bin/bash

# Schedules (or cancels) an auto-close for a popup after a few seconds of
# inactivity. Call this right after toggling an item's popup.
#
# Usage: popup_autoclose.sh <item_name> [seconds, default 5]

ITEM="$1"
DELAY="${2:-5}"
LOCK="/tmp/sketchybar_popup_${ITEM}.pid"

# Cancel any previously scheduled auto-close for this item, so re-opening it
# (or closing/re-opening in quick succession) always resets the timer.
if [ -f "$LOCK" ]; then
  kill "$(cat "$LOCK")" 2>/dev/null
  rm -f "$LOCK"
fi

STATE=$(sketchybar --query "$ITEM" | jq -r ".popup.drawing")
if [ "$STATE" = "on" ]; then
  (
    sleep "$DELAY"
    sketchybar --set "$ITEM" popup.drawing=off
    rm -f "$LOCK"
  ) &
  echo $! > "$LOCK"
fi
