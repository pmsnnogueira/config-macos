#!/bin/bash

# Active theme. One of: dark, light, auto
# "auto" follows the macOS system appearance and switches automatically
# when you toggle Dark Mode in System Settings.
# Change with: ./switch_theme.sh <dark|light|auto>
export SKETCHYBAR_THEME="auto"

# Resolves SKETCHYBAR_THEME into a concrete "dark" or "light" value.
resolve_theme() {
  if [ "$SKETCHYBAR_THEME" = "auto" ]; then
    if defaults read -g AppleInterfaceStyle >/dev/null 2>&1; then
      echo "dark"
    else
      echo "light"
    fi
  else
    echo "$SKETCHYBAR_THEME"
  fi
}
