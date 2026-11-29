#!/bin/bash

# Switch the active sketchybar theme and reload the bar.
# Usage: ./switch_theme.sh dark|light|auto

set -e

THEME="$1"
THEME_FILE="$HOME/.config/sketchybar/theme.sh"

if [[ "$THEME" != "dark" && "$THEME" != "light" && "$THEME" != "auto" ]]; then
  echo "Usage: $0 <dark|light|auto>"
  exit 1
fi

sed -i '' "s/export SKETCHYBAR_THEME=\".*\"/export SKETCHYBAR_THEME=\"$THEME\"/" "$THEME_FILE"

sketchybar --reload

echo "Switched sketchybar theme to: $THEME"
