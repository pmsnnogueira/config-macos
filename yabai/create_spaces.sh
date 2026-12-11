#!/bin/sh
#
# Keep DESIRED_SPACES_PER_DISPLAY spaces on every display. Never destroys a
# space that still has windows on it -- only empty spaces are removed to
# reach the target count. If there aren't enough empty spaces to trim down
# to the desired count, the extras are left alone instead of scattering
# windows onto neighboring spaces (which is what used to happen when
# plugging/unplugging an external monitor).
#
# This script is invoked from THREE uncoordinated triggers that can all
# fire within the same lid-open/hotplug event: yabai's own
# display_added/display_removed signals, and front_app.sh's
# display_change/system_woke/yabai_ready rebuild. Without serialization,
# two concurrent runs each compute MISSING against a stale space count
# and both create/destroy spaces to reach 9, overshooting and then
# correcting -- this is what caused spaces to visibly flicker in/out
# for a long time (confirmed via racing "Item not found" spam in
# sketchybar.err.log). front_app.sh already holds this same lock when
# it calls this script directly, so it sets
# SKETCHYBAR_REBUILD_LOCK_HELD to skip re-acquiring here (mkdir on an
# already-held lock would just block until its own holder's timeout).
# Budget raised 5s->20s to outlast front_app.sh's own worst-case hold
# time of this same lock (its settle-wait loop alone can take up to
# 10s) -- a shorter budget here just meant this script gave up waiting
# and barged ahead unprotected while that rebuild was still mid-flight.
LOCK_DIR="/tmp/sketchybar_spaces_rebuild_yabai.lock"

# Marker for sync_space_pills.sh: the create/focus loop below fires a
# yabai space_created signal for every space it creates (up to 9 for a
# display filling from empty), and each one used to run
# sync_space_pills.sh -- pure redundant work, since this script and its
# caller already rebuild every pill from scratch, and it meant a queue
# of up to 9 invocations each trying to touch pills before they existed
# yet (confirmed in sketchybar.err.log as a solid ~40s stretch of
# "front_app.2 not found" errors after a single wake, roughly one per
# queued run). Set for this whole script's run, regardless of which of
# the two call paths below is taken.
MARKER="/tmp/sketchybar_full_rebuild_yabai.marker"
touch "$MARKER"
trap 'rm -f "$MARKER" 2>/dev/null' EXIT

if [ -z "$SKETCHYBAR_REBUILD_LOCK_HELD" ]; then
  i=0
  while [ "$i" -lt 200 ]; do
    mkdir "$LOCK_DIR" 2>/dev/null && break
    i=$((i + 1))
    sleep 0.1
  done
  trap 'rmdir "$LOCK_DIR" 2>/dev/null; rm -f "$MARKER" 2>/dev/null' EXIT
fi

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
