#!/bin/bash

if [ "$SENDER" = "front_app_switched" ]; then
  # Native sketchybar event, backend-agnostic -- $INFO is the new front
  # app name, already reliable.
  sketchybar --set $NAME label="$INFO" drawing=on
elif [ "$SENDER" = "display_change" ] || [ "$SENDER" = "system_woke" ]; then
  # sketchybar drops display-pinned items on any monitor connect/
  # disconnect or sleep/wake, independent of which WM is running (see
  # ../front_app.sh for the AeroSpace side of this same fact, confirmed
  # by testing there first). macOS also fires display_change multiple
  # times for one physical connect -- same debounce fix as the
  # AeroSpace side, for the same reason.
  DEBOUNCE_FILE="/tmp/sketchybar_rebuild_debounce_yabai"
  MY_TOKEN="$$_$(date +%s%N)"
  echo "$MY_TOKEN" > "$DEBOUNCE_FILE"
  sleep 0.6
  [ "$(cat "$DEBOUNCE_FILE" 2>/dev/null)" = "$MY_TOKEN" ] || exit 0

  LOCK_DIR="/tmp/sketchybar_spaces_rebuild_yabai.lock"
  for _ in $(seq 1 50); do
    mkdir "$LOCK_DIR" 2>/dev/null && break
    sleep 0.1
  done
  trap 'rmdir "$LOCK_DIR" 2>/dev/null' EXIT

  prev_sb_count=""
  for _ in $(seq 1 40); do
    sb_count="$(sketchybar --query displays | jq 'length')"
    yabai_count="$(yabai -m query --displays | jq 'length')"
    [ "$sb_count" = "$yabai_count" ] && [ "$sb_count" = "$prev_sb_count" ] && break
    prev_sb_count="$sb_count"
    sleep 0.25
  done

  # Make sure every connected display actually has its 9 spaces before
  # the pills get rebuilt (yabai's own display_added/display_removed
  # signal already calls this too, but that fires independently of
  # sketchybar's own notification -- ordering between the two isn't
  # guaranteed, so this call is the one we can actually rely on).
  "$HOME/.config/yabai/create_spaces.sh"

  sketchybar --remove '/^space\..*/' --remove '/^spaces\..*/' > /dev/null 2>&1
  PLUGIN_DIR="$HOME/.config/sketchybar/plugins"
  source "$HOME/.config/sketchybar/colors.sh"
  source "$HOME/.config/sketchybar/items/yabai/spaces.sh"

  sketchybar --trigger yabai_space_change

  # Same reasoning as the AeroSpace side: one bounded follow-up a few
  # seconds later mops up anything the first pass got wrong, since
  # WindowServer/yabai/sketchybar each settle on their own schedule.
  # RETRY_PASS stops this from scheduling itself again indefinitely.
  if [ -z "$RETRY_PASS" ]; then
    ( sleep 2.5
      NAME="front_app" SENDER="display_change" RETRY_PASS=1 /bin/bash "$HOME/.config/sketchybar/plugins/yabai/front_app.sh"
    ) &
    disown
  fi
else
  # yabai_space_change: the app may not have changed (so
  # front_app_switched wouldn't fire) even though we landed on a space
  # with no windows at all -- only this case needs to ask yabai.
  APP="$(yabai -m query --windows --window 2>/dev/null | jq -r '.app // empty')"
  if [ -z "$APP" ]; then
    sketchybar --set $NAME drawing=off
  else
    sketchybar --set $NAME label="$APP" drawing=on
  fi

  # Safety net for the pill count: yabai's space_created/space_destroyed
  # signals (see yabairc) don't reliably fire for a Mission Control +/-
  # on this build. mission_control_exit does and is wired to the same
  # sync script, but this event fires on every single space switch
  # (proven reliable all session) -- a cheap extra check here catches
  # anything that still slips through, e.g. a space destroyed without
  # ever opening Mission Control.
  for y_id in $(yabai -m query --displays 2>/dev/null | jq -r '.[].index'); do
    real_count="$(yabai -m query --spaces --display "$y_id" 2>/dev/null | jq 'length')"
    [ -z "$real_count" ] && continue
    [ "$real_count" -gt 9 ] && real_count=9
    pill_count="$(sketchybar --query bar 2>/dev/null | jq --arg p "space.$y_id." '[.items[] | select(startswith($p))] | length')"
    if [ "$real_count" != "$pill_count" ]; then
      "$HOME/.config/sketchybar/plugins/yabai/sync_space_pills.sh" &
      disown
      break
    fi
  done
fi
