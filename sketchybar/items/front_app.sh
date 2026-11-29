#!/bin/bash

front_app=(
  script="$PLUGIN_DIR/front_app.sh"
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

# Root cause of the pill never updating: "associated_display=active" was
# silently blocking the item's own script from ever running automatically
# (confirmed by testing: removing it let routine/update_freq fire; events
# are the same script-execution path, so this was blocking them too).
sketchybar --add item front_app left           \
           --set front_app "${front_app[@]}"   \
           --subscribe front_app front_app_switched aerospace_workspace_change display_change system_woke
