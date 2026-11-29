#!/bin/bash

# Watches the macOS system appearance while SKETCHYBAR_THEME="auto" and
# reloads sketchybar whenever Dark Mode is toggled. Keeps polling (cheaply,
# no special permissions needed) even in manual dark/light mode, so
# switching back to "auto" is picked up without restarting anything.
# Started/restarted from sketchybarrc on every reload.

source "$HOME/.config/sketchybar/theme.sh"
LAST="$(resolve_theme)"

while true; do
  sleep 3
  source "$HOME/.config/sketchybar/theme.sh"

  if [ "$SKETCHYBAR_THEME" = "auto" ]; then
    CURRENT="$(resolve_theme)"
    if [ "$CURRENT" != "$LAST" ]; then
      LAST="$CURRENT"
      sketchybar --reload
    fi
  else
    LAST="$SKETCHYBAR_THEME"
  fi
done
