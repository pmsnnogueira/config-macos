#!/bin/bash

SPACE_ICONS=("1" "2" "3" "4" "5" "6" "7" "8" "9")

# Focus workspace on click (AeroSpace workspace, not a real macOS Space).
# One set of 9 pills per connected monitor, each pinned to its own bar.

sketchybar --add event aerospace_workspace_change

# On initial sketchybarrc load this file runs before items/front_app.sh,
# so items naturally land in the right place. When re-run later (display
# hotplug rebuild, see plugins/front_app.sh), front_app already exists and
# newly (re)created items would otherwise get appended after everything
# else on the left -- so pin them back to their spot with --move instead.
FRONT_APP_EXISTS=0
sketchybar --query front_app >/dev/null 2>&1 && FRONT_APP_EXISTS=1

# sketchybar's display "arrangement-id" and AeroSpace's "monitor-id" do NOT
# use the same numbering (verified: can be reversed). Map one to the other
# by display name, via DirectDisplayID -> system_profiler name -> AeroSpace
# monitor-name. No associative arrays here: macOS ships bash 3.2 (sketchybar
# always runs config scripts with /bin/bash, ignoring any newer bash on
# PATH), which lacks `declare -A`.

ARR_IDS=()
DIRECT_IDS=()
while IFS='|' read -r a d; do
  [ -z "$a" ] && continue
  ARR_IDS+=("$a")
  DIRECT_IDS+=("$d")
done < <(sketchybar --query displays | jq -r '.[] | (.["arrangement-id"]|tostring) + "|" + (.DirectDisplayID|tostring)')

SP_IDS=()
SP_NAMES=()
while IFS='|' read -r d n; do
  [ -z "$d" ] && continue
  SP_IDS+=("$d")
  SP_NAMES+=("$n")
done < <(system_profiler SPDisplaysDataType -json 2>/dev/null | jq -r '.SPDisplaysDataType[].spdisplays_ndrvs[] | ._spdisplays_displayID + "|" + ._name')

AS_IDS=()
AS_NAMES=()
while IFS='|' read -r i n; do
  [ -z "$i" ] && continue
  AS_IDS+=("$i")
  AS_NAMES+=("$n")
done < <(aerospace list-monitors --format '%{monitor-id}|%{monitor-name}')

RESULT_ARR=()
RESULT_AS=()

for idx in "${!ARR_IDS[@]}"; do
  arr_id="${ARR_IDS[$idx]}"
  direct_id="${DIRECT_IDS[$idx]}"

  dname=""
  for j in "${!SP_IDS[@]}"; do
    if [ "${SP_IDS[$j]}" = "$direct_id" ]; then
      dname="${SP_NAMES[$j]}"
      break
    fi
  done

  as_id=""
  for j in "${!AS_IDS[@]}"; do
    if [ "${AS_NAMES[$j]}" = "$dname" ]; then
      as_id="${AS_IDS[$j]}"
      break
    fi
  done

  if [ -n "$as_id" ]; then
    RESULT_ARR+=("$arr_id")
    RESULT_AS+=("$as_id")
  fi
done

# Whatever AeroSpace monitor wasn't claimed by a name match (e.g. the
# built-in display, named differently by system_profiler vs AeroSpace)
# pairs by elimination with whatever sketchybar arrangement is left over.
for idx in "${!ARR_IDS[@]}"; do
  arr_id="${ARR_IDS[$idx]}"

  already=false
  for r in "${RESULT_ARR[@]}"; do
    [ "$r" = "$arr_id" ] && already=true && break
  done
  $already && continue

  for j in "${!AS_IDS[@]}"; do
    as_id="${AS_IDS[$j]}"

    used=false
    for u in "${RESULT_AS[@]}"; do
      [ "$u" = "$as_id" ] && used=true && break
    done
    $used && continue

    RESULT_ARR+=("$arr_id")
    RESULT_AS+=("$as_id")
    break
  done
done

for idx in "${!RESULT_ARR[@]}"; do
  arr_id="${RESULT_ARR[$idx]}"
  as_id="${RESULT_AS[$idx]}"

  for i in "${!SPACE_ICONS[@]}"; do
    sid=$(($i+1))
    name="space.$as_id.$sid"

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
      script="$PLUGIN_DIR/space.sh"
    )

    sketchybar --add item "$name" left     \
               --set "$name" "${space[@]}" \
               --subscribe "$name" mouse.clicked aerospace_workspace_change

    [ "$FRONT_APP_EXISTS" = "1" ] && sketchybar --move "$name" before front_app
  done

  spaces=(
    background.color=$BACKGROUND_1
    background.border_color=$BACKGROUND_2
    background.border_width=2
    background.drawing=on
  )

  sketchybar --add bracket "spaces.$as_id" "/space\.$as_id\..*/" \
             --set "spaces.$as_id" "${spaces[@]}"
done
