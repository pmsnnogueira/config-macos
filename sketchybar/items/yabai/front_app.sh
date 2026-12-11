#!/bin/bash

# Triggered by the Hammerspoon wake watcher (~/.config/hammerspoon/init.lua)
# once it confirms yabai actually responded after a sleep/wake -- see that
# file's comment for why system_woke/display_change alone aren't enough.
# Optional: if Hammerspoon isn't installed, this event is simply never
# fired and nothing here changes.
sketchybar --add event yabai_ready

front_app_style=(
  script="$PLUGIN_DIR/yabai/front_app.sh"
  icon.drawing=off
  padding_left=$PILL_GAP
  padding_right=$PILL_GAP
  label.color=$LABEL_COLOR
  label.font="$FONT:Black:12.0"
  label.padding_left=$LABEL_ONLY_PADDING
  label.padding_right=$LABEL_ONLY_PADDING
  background.drawing=$ITEM_PILL_DRAWING
  background.color=$BACKGROUND_1
  background.border_color=$BACKGROUND_2
  background.border_width=2
)

# One front_app.<yabai display index> item per connected display, each
# pinned to its own display via `display=<sketchybar arrangement-id>` --
# shows only the focused app for THAT display/space (see
# plugins/yabai/front_app.sh), instead of a single shared item mirroring
# whichever app is globally frontmost across every screen (focusing a
# window on the external monitor used to also change the laptop's pill
# too, since there was only ever one item, drawn on every bar).
#
# sketchybar's own display numbering ("arrangement-id") doesn't
# necessarily match yabai's "index" for the same physical display, so
# they're paired by frame origin (x,y) -- both ultimately come from the
# same CGDisplayBounds, so this is an exact match. Same technique as
# items/yabai/spaces.sh (kept separate here since that file also handles
# the elimination-fallback pairing for space pills specifically).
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

for idx in "${!YABAI_IDS[@]}"; do
  y_id="${YABAI_IDS[$idx]}"
  yx="${YABAI_X[$idx]}"; yy="${YABAI_Y[$idx]}"

  arr_id=""
  for j in "${!ARR_IDS[@]}"; do
    if awk -v a="$yx" -v b="${ARR_X[$j]}" -v c="$yy" -v d="${ARR_Y[$j]}" \
         'BEGIN{dx=a-b; if(dx<0)dx=-dx; dy=c-d; if(dy<0)dy=-dy; exit !(dx<1 && dy<1)}'; then
      arr_id="${ARR_IDS[$j]}"
      break
    fi
  done
  # Fallback if frame-matching somehow misses: use yabai's own index. Best
  # effort only -- worst case this one display's pill ends up pinned to
  # the wrong (or no) screen until the next rebuild re-pairs it.
  [ -z "$arr_id" ] && arr_id="$y_id"

  name="front_app.$y_id"
  sketchybar --add item "$name" left                                   \
             --set "$name" "${front_app_style[@]}" display=$arr_id     \
             --subscribe "$name" front_app_switched yabai_space_change \
                                 display_change system_woke yabai_ready
done
