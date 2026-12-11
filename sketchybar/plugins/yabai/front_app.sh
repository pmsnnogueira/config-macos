#!/bin/bash

# Sets front_app.$1 to the focused app on that display's current space --
# "focused" meaning the window with has-focus if the display is the one
# actually OS-focused right now, otherwise just the topmost window on
# that display's visible space (best-effort "last active app" for a
# display that isn't the one you're currently interacting with).
set_front_app_for_display() {
  local y_id="$1"
  local app
  app="$(yabai -m query --windows --display "$y_id" 2>/dev/null \
           | jq -r '[.[] | select(."is-visible")] | (map(select(."has-focus")) + .)[0].app // empty')"

  if [ -z "$app" ]; then
    sketchybar --set "front_app.$y_id" drawing=off
  else
    sketchybar --set "front_app.$y_id" label="$app" drawing=on
  fi
}

update_all_front_apps() {
  for y_id in $(yabai -m query --displays 2>/dev/null | jq -r '.[].index'); do
    set_front_app_for_display "$y_id"
  done
}

if [ "$SENDER" = "front_app_switched" ] || [ "$SENDER" = "yabai_space_change" ]; then
  # Recomputed for every display on both events rather than just the one
  # that notionally changed: front_app_switched only tells us the new
  # globally-frontmost app, not which display its window is on, and
  # yabai_space_change doesn't carry that info either -- cheap enough to
  # just re-derive all of them straight from yabai each time.
  update_all_front_apps

  if [ "$SENDER" = "yabai_space_change" ]; then
    # Safety net for the pill count: yabai's space_created/space_destroyed
    # signals (see yabairc) don't reliably fire for a Mission Control +/-
    # on this build. mission_control_exit does and is wired to the same
    # sync script, but this event fires on every single space switch
    # (proven reliable all session) -- a cheap extra check here catches
    # anything that still slips through, e.g. a space destroyed without
    # ever opening Mission Control.
    for y_id in $(yabai -m query --displays 2>/dev/null | jq -r '.[].index'); do
      real_count="$(yabai -m query --spaces --display "$y_id" 2>/dev/null | jq 'length')"
      [ -z "$real_count" ] && continue
      [ "$real_count" -gt 9 ] && real_count=9
      pill_count="$(sketchybar --query bar 2>/dev/null | jq --arg p "space.$y_id." '[.items[] | select(startswith($p))] | length')"
      if [ "$real_count" != "$pill_count" ]; then
        "$HOME/.config/sketchybar/plugins/yabai/sync_space_pills.sh" &
        disown
        break
      fi
    done
  fi
elif [ "$SENDER" = "display_change" ] || [ "$SENDER" = "system_woke" ] || [ "$SENDER" = "yabai_ready" ]; then
  # sketchybar drops display-pinned items on any monitor connect/
  # disconnect or sleep/wake, independent of which WM is running (see
  # ../front_app.sh for the AeroSpace side of this same fact, confirmed
  # by testing there first). macOS also fires display_change multiple
  # times for one physical connect -- same debounce fix as the
  # AeroSpace side, for the same reason.
  #
  # yabai_ready is a third, optional trigger: fired by the Hammerspoon
  # wake watcher (~/.config/hammerspoon/init.lua) only once it has
  # confirmed yabai is actually responding again post-wake, since
  # system_woke/display_change can fire before yabai's socket is back up
  # and the wait loop below has a bounded timeout that isn't always long
  # enough (confirmed in sketchybar.err.log: "yabai-msg: failed to
  # connect to socket.."). Safe to run through the same debounce/lock
  # path as the others -- if a system_woke-triggered run already fixed
  # things, this one just finds nothing to change.
  #
  # Measured by instrumenting this exact gate: a real hotplug/wake
  # re-fires these events spaced anywhere from ~0.3s to ~2s apart, not
  # tightly bunched. A 0.6s quiet-period was too short to catch that --
  # most re-fires each won their own debounce race and ran a full
  # remove+rebuild (visible as pills flickering out and back in), which
  # is why it kept "flicking" heavily on connect even with the lock
  # below in place. 3s comfortably covers the observed spacing so the
  # whole burst collapses into the one rebuild that's actually last.
  DEBOUNCE_FILE="/tmp/sketchybar_rebuild_debounce_yabai"
  MY_TOKEN="$$_$(date +%s%N)"
  echo "$MY_TOKEN" > "$DEBOUNCE_FILE"
  sleep 3
  [ "$(cat "$DEBOUNCE_FILE" 2>/dev/null)" = "$MY_TOKEN" ] || exit 0

  # Retry budget raised from 5s to 20s: the settle-wait loop just below
  # alone can take up to 10s (40 * 0.25s) before this section even gets
  # to the actual rebuild, so a second invocation stuck waiting on this
  # mkdir with only a 5s budget would give up and barge ahead
  # unprotected while the first was still mid-rebuild -- confirmed as
  # the source of the "Item not found"/"Move ... not found" spam in
  # sketchybar.err.log even with the lock in place. This script doesn't
  # verify the mkdir actually succeeded before proceeding (matches the
  # existing convention elsewhere), so the budget has to outlast the
  # critical section it's guarding, not just be "generous".
  LOCK_DIR="/tmp/sketchybar_spaces_rebuild_yabai.lock"
  for _ in $(seq 1 200); do
    mkdir "$LOCK_DIR" 2>/dev/null && break
    sleep 0.1
  done
  trap 'rmdir "$LOCK_DIR" 2>/dev/null' EXIT

  prev_sb_count=""
  for _ in $(seq 1 40); do
    sb_count="$(sketchybar --query displays | jq 'length')"
    yabai_count="$(yabai -m query --displays | jq 'length')"
    [ "$sb_count" = "$yabai_count" ] && [ "$sb_count" = "$prev_sb_count" ] && break
    prev_sb_count="$sb_count"
    sleep 0.25
  done

  # Make sure every connected display actually has its 9 spaces before
  # the pills get rebuilt (yabai's own display_added/display_removed
  # signal already calls this too, but that fires independently of
  # sketchybar's own notification -- ordering between the two isn't
  # guaranteed, so this call is the one we can actually rely on).
  # SKETCHYBAR_REBUILD_LOCK_HELD tells create_spaces.sh we already hold
  # LOCK_DIR, so it doesn't try to re-acquire it and deadlock against
  # itself.
  SKETCHYBAR_REBUILD_LOCK_HELD=1 "$HOME/.config/yabai/create_spaces.sh"

  # Caught live by instrumenting this gate: display_change can fire in
  # rapid bursts with zero actual topology change (yabai/sketchybar both
  # report a stable display+space count throughout, no sleep/wake, no
  # logged display reconfiguration -- root cause still unclear, possibly
  # a driver/GPU quirk, but it doesn't matter for what sketchybar should
  # do about it). Every prior fix here made the eventual full
  # remove+rebuild cheaper/safer, but still ran it unconditionally on
  # every single one of these -- each one its own visible flicker even
  # though nothing was wrong. Skip the expensive, visible remove+rebuild
  # entirely when what's already on the bar already matches what yabai
  # reports right now; still worth the cheap per-item refresh below in
  # case labels drifted, just not the teardown.
  EXPECTED_FINGERPRINT=""
  ACTUAL_FINGERPRINT=""
  for y_id in $(yabai -m query --displays 2>/dev/null | jq -r '.[].index' | sort -n); do
    real_count="$(yabai -m query --spaces --display "$y_id" 2>/dev/null | jq 'length')"
    [ "$real_count" -gt 9 ] 2>/dev/null && real_count=9
    EXPECTED_FINGERPRINT="${EXPECTED_FINGERPRINT}${y_id}:${real_count},"

    if sketchybar --query "front_app.$y_id" >/dev/null 2>&1; then
      pill_count="$(sketchybar --query bar 2>/dev/null | jq --arg p "space.$y_id." '[.items[] | select(startswith($p))] | length')"
    else
      pill_count="MISSING"
    fi
    ACTUAL_FINGERPRINT="${ACTUAL_FINGERPRINT}${y_id}:${pill_count},"
  done

  if [ "$EXPECTED_FINGERPRINT" = "$ACTUAL_FINGERPRINT" ] && [ -n "$EXPECTED_FINGERPRINT" ]; then
    update_all_front_apps
    sketchybar --trigger yabai_space_change
  else
    # front_app.* removed and recreated first (display topology may have
    # changed -- a display can gain/lose its own pill), then spaces.sh so
    # its --move "before front_app.$y_id" lands the space pills correctly.
    sketchybar --remove '/^space\..*/' --remove '/^spaces\..*/' --remove '/^front_app\..*/' > /dev/null 2>&1
    PLUGIN_DIR="$HOME/.config/sketchybar/plugins"
    source "$HOME/.config/sketchybar/colors.sh"
    source "$HOME/.config/sketchybar/items/yabai/front_app.sh"
    source "$HOME/.config/sketchybar/items/yabai/spaces.sh"

    update_all_front_apps
    sketchybar --trigger yabai_space_change

    # Same reasoning as the AeroSpace side: one bounded follow-up a few
    # seconds later mops up anything the first pass got wrong, since
    # WindowServer/yabai/sketchybar each settle on their own schedule.
    # RETRY_PASS stops this from scheduling itself again indefinitely.
    # Only scheduled when an actual rebuild just ran -- a no-op pass has
    # nothing for a follow-up to mop up.
    if [ -z "$RETRY_PASS" ]; then
      ( sleep 2.5
        SENDER="display_change" RETRY_PASS=1 /bin/bash "$HOME/.config/sketchybar/plugins/yabai/front_app.sh"
      ) &
      disown
    fi
  fi
fi
