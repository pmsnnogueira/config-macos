#!/bin/bash
# Switch which window-manager backend is active. Everything else
# (sketchybarrc, skhd) only reads wm/current -- this is the one script
# that actually starts/stops a backend. Adding a third backend later is
# just: a new case arm here + a new `skhd/<name>/skhdrc` +
# `sketchybar/items/<name>/` + `sketchybar/plugins/<name>/`.
#
# usage: switch.sh yabai|aerospace

set -e

TARGET="$1"
case "$TARGET" in
  yabai|aerospace) ;;
  *) echo "usage: switch.sh yabai|aerospace" >&2; exit 1 ;;
esac

WM_DIR="$HOME/.config/wm"
CURRENT="$(cat "$WM_DIR/current" 2>/dev/null || echo aerospace)"

if [ "$CURRENT" = "$TARGET" ]; then
  echo "já está em $TARGET"
else
  case "$CURRENT" in
    aerospace) osascript -e 'quit app "AeroSpace"' 2>/dev/null ;;
    # Confirmed by testing: `yabai --stop-service` alone doesn't actually
    # keep it down -- its launchd plist has KeepAlive on anything but a
    # clean exit, so it silently relaunches itself seconds later. bootout
    # is the only thing that actually removes the job instead of just
    # asking the still-supervised process to exit.
    yabai)     launchctl bootout "gui/$(id -u)/com.asmvik.yabai" 2>/dev/null ;;
  esac

  # Confirmed by testing: AeroSpace's own start-at-login setting survives
  # independently of wm/current -- it came back on its own after a macOS
  # restart while yabai was the active backend and the two fought over
  # the same windows' layout. Keep it in lockstep with whichever backend
  # is being switched to, so a future reboot can't silently resurrect the
  # one that's supposed to be off.
  AEROSPACE_TOML="$HOME/.config/aerospace/aerospace.toml"
  if [ "$TARGET" = "aerospace" ]; then
    sed -i '' 's/^start-at-login = false/start-at-login = true/' "$AEROSPACE_TOML"
  else
    sed -i '' 's/^start-at-login = true/start-at-login = false/' "$AEROSPACE_TOML"
  fi

  cp "$HOME/.config/skhd/$TARGET/skhdrc" "$HOME/.config/skhd/skhdrc"

  case "$TARGET" in
    yabai)     yabai --start-service ;;
    aerospace) open -a AeroSpace ;;
  esac

  # skhd auto-reloads on file change via fsevents, but a restart
  # guarantees it actually picks up the new file instead of relying on
  # that. Calling skhd's own --start-service directly (not `brew
  # services`) -- Homebrew's tap-trust feature blocks `brew services`
  # for formulae outside homebrew/core, and juggling that isn't worth it
  # for a plain restart.
  skhd --restart-service > /dev/null 2>&1

  echo "$TARGET" > "$WM_DIR/current"
fi

sleep 1
sketchybar --reload
echo "mudado para $TARGET"
