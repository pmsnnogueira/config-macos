#!/bin/bash

# Visually leftmost in the system.stats pill (sketchybar stacks "right"
# items so the first one added ends up rightmost) -- keeps the normal
# default left-edge padding (matches every other pill) and only tightens
# its right side, which faces cpu.percent inside the shared pill.
ram=(
  script="$PLUGIN_DIR/ram.sh"
  icon=$RAM_ICON
  icon.font="MesloLGMDZ Nerd Font:Regular:14.0"
  icon.color=$ICON_COLOR
  label=RAM
  label.padding_right=5
  padding_right=0
  update_freq=15
  updates=on
)

system_stats=(
  background.drawing=$ITEM_PILL_DRAWING
  background.color=$BACKGROUND_1
  background.border_color=$BACKGROUND_2
  background.border_width=2
)

sketchybar --add item ram right                        \
           --set ram "${ram[@]}"                       \
                                                        \
           --add bracket system.stats cpu.percent ram  \
           --set system.stats "${system_stats[@]}"
