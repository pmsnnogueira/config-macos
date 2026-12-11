#!/bin/bash
# Surgical pill-count sync: adds/removes only the pills that differ from
# however many spaces actually exist right now, per display -- no full
# remove+rebuild of everything (that's items/yabai/spaces.sh's job, for
# hotplug/wake, where display pinning itself needs redoing). Called from
# plugins/yabai/front_app.sh whenever a mismatch is detected.

# front_app.sh's full rebuild sets this marker for its entire duration.
# While it's set, every pill this script could possibly touch is about
# to be removed and rebuilt from scratch anyway (that rebuild calls
# create_spaces.sh itself, then re-sources items/yabai/spaces.sh) -- so
# running here is pure redundant work. Worse, create_spaces.sh briefly
# focuses every space it creates, and each focus change fires yabai's
# space_created signal straight into this script -- up to 9 queued
# invocations for one display filling from empty, each one previously
# waiting on the lock below and then querying front_app.$y_id before
# the rebuild had gotten around to recreating it. Confirmed in
# sketchybar.err.log as a solid ~40s stretch of "front_app.2 not found"
# errors, roughly one per second, after a single wake -- one per queued
# run. Skipping outright while the marker is set removes the queue
# entirely instead of just serializing it.
[ -f "/tmp/sketchybar_full_rebuild_yabai.marker" ] && exit 0

# Same lock front_app.sh's display_change/system_woke/yabai_ready
# rebuild uses: without it, this script (fired on every single
# space_created/space_destroyed signal -- up to 8 in a row while
# create_spaces.sh fills a freshly-connected display) raced that full
# remove+rebuild and its own concurrent invocations, each one
# --set/--move-ing pills a sibling run had already removed (the "Item
# not found" spam in sketchybar.err.log). Nothing else holds this lock
# when yabai fires these signals, so always acquire it here (unlike
# create_spaces.sh, there's no skip-if-held case to worry about).
# Budget raised 5s->20s to outlast front_app.sh's own worst-case hold
# time (its settle-wait loop alone can take up to 10s) -- a shorter
# budget here just meant this script gave up waiting and barged ahead
# unprotected while that rebuild was still mid-flight, which is exactly
# where the "Item not found" spam kept coming from even with the lock
# already in place.
LOCK_DIR="/tmp/sketchybar_spaces_rebuild_yabai.lock"
for _ in $(seq 1 200); do
  mkdir "$LOCK_DIR" 2>/dev/null && break
  sleep 0.1
done
trap 'rmdir "$LOCK_DIR" 2>/dev/null' EXIT

source "$HOME/.config/sketchybar/colors.sh"
PLUGIN_DIR="$HOME/.config/sketchybar/plugins"

for y_id in $(yabai -m query --displays 2>/dev/null | jq -r '.[].index'); do
  FRONT_APP_EXISTS=0
  sketchybar --query "front_app.$y_id" >/dev/null 2>&1 && FRONT_APP_EXISTS=1

  real_count="$(yabai -m query --spaces --display "$y_id" 2>/dev/null | jq 'length')"
  [ -z "$real_count" ] && continue
  [ "$real_count" -gt 9 ] && real_count=9

  pill_count="$(sketchybar --query bar 2>/dev/null | jq --arg p "space.$y_id." '[.items[] | select(startswith($p))] | length')"
  [ -z "$pill_count" ] && pill_count=0
  [ "$real_count" = "$pill_count" ] && continue

  if [ "$real_count" -gt "$pill_count" ]; then
    # Same frame-origin match as items/yabai/spaces.sh, just for this one
    # display instead of pairing all of them -- avoids redoing that
    # whole dance just to find one arrangement-id.
    y_x="$(yabai -m query --displays --display "$y_id" 2>/dev/null | jq -r '.frame.x')"
    y_y="$(yabai -m query --displays --display "$y_id" 2>/dev/null | jq -r '.frame.y')"
    arr_id=""
    while IFS='|' read -r a x y; do
      [ -z "$a" ] && continue
      if awk -v a="$x" -v b="$y_x" -v c="$y" -v d="$y_y" \
           'BEGIN{dx=a-b; if(dx<0)dx=-dx; dy=c-d; if(dy<0)dy=-dy; exit !(dx<1 && dy<1)}'; then
        arr_id="$a"
        break
      fi
    done < <(sketchybar --query displays | jq -r '.[] | (.["arrangement-id"]|tostring) + "|" + (.frame.x|tostring) + "|" + (.frame.y|tostring)')
    [ -z "$arr_id" ] && continue

    for ((sid = pill_count + 1; sid <= real_count; sid++)); do
      name="space.$y_id.$sid"
      space=(
        icon="$sid"
        icon.padding_left=10
        icon.padding_right=15
        padding_left=2
        padding_right=2
        label.padding_right=20
        icon.highlight_color=$RED
        label.font="sketchybar-app-font:Regular:16.0"
        label.background.height=26
        label.background.drawing=on
        label.background.color=$BACKGROUND_2
        label.background.corner_radius=$SPACE_LABEL_RADIUS
        label.drawing=off
        display=$arr_id
        script="$PLUGIN_DIR/yabai/space.sh"
      )

      sketchybar --add item "$name" left     \
                 --set "$name" "${space[@]}" \
                 --subscribe "$name" mouse.clicked yabai_space_change

      [ "$FRONT_APP_EXISTS" = "1" ] && sketchybar --move "$name" before "front_app.$y_id"
    done
  else
    for ((sid = real_count + 1; sid <= pill_count; sid++)); do
      sketchybar --remove "space.$y_id.$sid" > /dev/null 2>&1
    done
  fi

  # The bracket's own background only spans whatever member list it had
  # at creation time -- confirmed by testing: re-issuing `--add bracket`
  # with the same regex on an already-existing bracket is a silent no-op
  # (prints "already exists", width unchanged), so an item added after
  # the fact renders with no pill background around it at all. Removing
  # and recreating it is the only way to make it pick up the current
  # member list.
  sketchybar --remove "spaces.$y_id" > /dev/null 2>&1
  spaces=(
    background.color=$BACKGROUND_1
    background.border_color=$BACKGROUND_2
    background.border_width=2
    background.drawing=on
  )
  sketchybar --add bracket "spaces.$y_id" "/space\.$y_id\..*/" \
             --set "spaces.$y_id" "${spaces[@]}"
done

sketchybar --trigger yabai_space_change
