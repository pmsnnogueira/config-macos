#!/bin/bash

front_app=(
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

sketchybar --add item front_app left           \
           --set front_app "${front_app[@]}"   \
           --subscribe front_app front_app_switched yabai_space_change display_change system_woke
