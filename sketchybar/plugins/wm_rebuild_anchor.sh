#!/bin/bash

# Root cause this exists to fix: front_app.<id>/front_app are the ONLY
# items subscribed to display_change/system_woke/yabai_ready (see
# items/yabai/front_app.sh and items/front_app.sh) -- they're created by
# querying yabai/AeroSpace, which can silently return nothing if the WM
# isn't responding yet (confirmed: a boot/wake where yabai wasn't ready
# the moment this ran left front_app.* never created, logging no error
# at all). Once that happens there is no subscriber left to catch the
# *next* retry either, so the pills stay gone until a full sketchybar
# reload. This item is created unconditionally in sketchybarrc itself,
# independent of whether the WM ever answered, so there's always at
# least one subscriber to fall back on. Duplicate invocations alongside
# the real front_app.* items are harmless -- both paths already
# debounce/lock against each other.
WM_BACKEND="$(cat "$HOME/.config/wm/current" 2>/dev/null || echo aerospace)"
if [ "$WM_BACKEND" = "yabai" ]; then
  exec "$HOME/.config/sketchybar/plugins/yabai/front_app.sh"
else
  exec "$HOME/.config/sketchybar/plugins/front_app.sh"
fi
