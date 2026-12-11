#!/bin/bash

# yabai backend equivalent of ../spaces.sh (AeroSpace). Same visual
# design (9 numbered pills per monitor, bracket background) -- only the
# underlying commands differ. One set of 9 pills per connected display.

SPACE_ICONS=("1" "2" "3" "4" "5" "6" "7" "8" "9")

sketchybar --add event yabai_space_change

# Pair sketchybar's "arrangement-id" with yabai's own display "index" by
# matching frame origin (x,y) -- both ultimately come from the same
# CGDisplayBounds, so this is an exact match and doesn't need the
# fragile name-matching the AeroSpace side has to do (AeroSpace's CLI
# doesn't expose frame geometry at all; yabai's query does).
ARR_IDS=(); ARR_X=(); ARR_Y=()
while IFS='|' read -r a x y; do
  [ -z "$a" ] && continue
  ARR_IDS+=("$a"); ARR_X+=("$x"); ARR_Y+=("$y")
done < <(sketchybar --query displays | jq -r '.[] | (.["arrangement-id"]|tostring) + "|" + (.frame.x|tostring) + "|" + (.frame.y|tostring)')

YABAI_IDS=(); YABAI_X=(); YABAI_Y=()
while IFS='|' read -r i x y; do
  [ -z "$i" ] && continue
  YABAI_IDS+=("$i"); YABAI_X+=("$x"); YABAI_Y+=("$y")
done < <(yabai -m query --displays | jq -r '.[] | (.index|tostring) + "|" + (.frame.x|tostring) + "|" + (.frame.y|tostring)')

RESULT_ARR=(); RESULT_YABAI=()

for idx in "${!ARR_IDS[@]}"; do
  arr_id="${ARR_IDS[$idx]}"
  ax="${ARR_X[$idx]}"; ay="${ARR_Y[$idx]}"

  y_id=""
  for j in "${!YABAI_IDS[@]}"; do
    if awk -v a="$ax" -v b="${YABAI_X[$j]}" -v c="$ay" -v d="${YABAI_Y[$j]}" \
         'BEGIN{dx=a-b; if(dx<0)dx=-dx; dy=c-d; if(dy<0)dy=-dy; exit !(dx<1 && dy<1)}'; then
      y_id="${YABAI_IDS[$j]}"
      break
    fi
  done

  if [ -n "$y_id" ]; then
    RESULT_ARR+=("$arr_id")
    RESULT_YABAI+=("$y_id")
  fi
done

# Belt-and-suspenders fallback, same spirit as ../spaces.sh: anything
# frame-matching didn't pair gets paired by elimination (sorted order)
# instead of being silently dropped.
for idx in "${!ARR_IDS[@]}"; do
  arr_id="${ARR_IDS[$idx]}"

  already=false
  for r in "${RESULT_ARR[@]}"; do
    [ "$r" = "$arr_id" ] && already=true && break
  done
  $already && continue

  for j in "${!YABAI_IDS[@]}"; do
    y_id="${YABAI_IDS[$j]}"

    used=false
    for u in "${RESULT_YABAI[@]}"; do
      [ "$u" = "$y_id" ] && used=true && break
    done
    $used && continue

    RESULT_ARR+=("$arr_id")
    RESULT_YABAI+=("$y_id")
    break
  done
done

for idx in "${!RESULT_ARR[@]}"; do
  arr_id="${RESULT_ARR[$idx]}"
  y_id="${RESULT_YABAI[$idx]}"

  # See ../spaces.sh for why this matters: on a display_change rebuild,
  # items created after this display's front_app.$y_id already exists
  # need --move to land back in the right spot instead of appending
  # after everything else.
  FRONT_APP_EXISTS=0
  sketchybar --query "front_app.$y_id" >/dev/null 2>&1 && FRONT_APP_EXISTS=1

  # Per user decision: pills track however many spaces actually exist on
  # this display right now (capped at 9, cmd+1..9's range) -- destroying
  # a space shrinks the pill count and it stays shrunk, it's not
  # replenished back to 9 (that's create_spaces.sh's job, and it's
  # intentionally only wired to monitor hotplug, not to this).
  SPACE_COUNT="$(yabai -m query --spaces --display "$y_id" 2>/dev/null | jq 'length')"
  [ -z "$SPACE_COUNT" ] && SPACE_COUNT=0
  [ "$SPACE_COUNT" -gt 9 ] && SPACE_COUNT=9

  for ((sid=1; sid<=SPACE_COUNT; sid++)); do
    i=$((sid-1))
    name="space.$y_id.$sid"

    space=(
      icon=${SPACE_ICONS[i]}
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

  spaces=(
    background.color=$BACKGROUND_1
    background.border_color=$BACKGROUND_2
    background.border_width=2
    background.drawing=on
  )

  sketchybar --add bracket "spaces.$y_id" "/space\.$y_id\..*/" \
             --set "spaces.$y_id" "${spaces[@]}"
done
