#!/bin/bash

# Visually rightmost in the system.stats pill (sketchybar stacks "right"
# items so the first one added ends up rightmost) -- keeps the normal
# default right-edge padding (matches every other pill) and only tightens
# its left side, which faces ram inside the shared pill.
cpu_percent=(
  icon=$CPU_ICON
  icon.font="MesloLGMDZ Nerd Font:Regular:14.0"
  icon.color=$ICON_COLOR
  icon.padding_left=5
  padding_left=0
  label=CPU
  update_freq=2
  mach_helper="$HELPER"
)

sketchybar --add item cpu.percent right      \
           --set cpu.percent "${cpu_percent[@]}"
