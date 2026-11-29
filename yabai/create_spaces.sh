#!/bin/sh
#
# Keep DESIRED_SPACES_PER_DISPLAY spaces on every display. Never destroys a
# space that still has windows on it -- only empty spaces are removed to
# reach the target count. If there aren't enough empty spaces to trim down
# to the desired count, the extras are left alone instead of scattering
# windows onto neighboring spaces (which is what used to happen when
# plugging/unplugging an external monitor).

DESIRED_SPACES_PER_DISPLAY=9

DISPLAYS="$(yabai -m query --displays | jq -r '.[].index')"

# Confirmed by testing: a space created via `space --create` can sit in
# a half-registered state -- it exists (shows up in `query --spaces`,
# gets a pill here) but doesn't reliably render/behave until something
# actually visits it, e.g. opening Control Center/Mission Control once.
# Briefly focusing each new space right after creating it, then
# restoring whatever was focused before, forces that registration
# immediately instead of leaving it until the user happens to open
# Mission Control themselves.
ORIGINAL_FOCUS="$(yabai -m query --spaces --space | jq -r '.index' 2>/dev/null)"

for d in $DISPLAYS; do
  LINES="$(yabai -m query --spaces --display "$d" | jq -r '.[] | "\(.index) \(.windows | length)"')"
  COUNT="$(printf '%s\n' "$LINES" | grep -c .)"
  MISSING=$((DESIRED_SPACES_PER_DISPLAY - COUNT))

  if [ "$MISSING" -gt 0 ]; then
    # --create takes a DISPLAY_SEL (which display to create the space
    # on), not a space index -- "$d" is this loop's own display index.
    # (A previous version of this script passed an incrementing space
    # index here instead, which current yabai rejects outright:
    # "could not locate display with arrangement index 'N'".)
    for i in $(seq 1 "$MISSING"); do
      yabai -m space --create "$d"
      NEW_SID="$(yabai -m query --spaces --display "$d" | jq -r '.[-1].index')"
      [ -n "$NEW_SID" ] && [ "$NEW_SID" != "null" ] && yabai -m space --focus "$NEW_SID" 2>/dev/null
    done
  elif [ "$MISSING" -lt 0 ]; then
    TO_REMOVE=$((-MISSING))
    REMOVED=0
    for s in $(printf '%s\n' "$LINES" | awk '$2 == 0 {print $1}' | sort -rn); do
      [ "$REMOVED" -ge "$TO_REMOVE" ] && break
      yabai -m space --destroy "$s"
      REMOVED=$((REMOVED + 1))
    done
    # Not enough empty spaces to reach DESIRED_SPACES_PER_DISPLAY -- leave
    # the occupied ones in place rather than destroying them.
  fi
done

if [ -n "$ORIGINAL_FOCUS" ] && [ "$ORIGINAL_FOCUS" != "null" ]; then
  yabai -m space --focus "$ORIGINAL_FOCUS" 2>/dev/null
fi

sketchybar --trigger space_change --trigger windows_on_spaces
