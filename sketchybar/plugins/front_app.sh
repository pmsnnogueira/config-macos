#!/bin/bash

if [ "$SENDER" = "front_app_switched" ]; then
  # Native event: $INFO is the new front app name, already reliable --
  # querying AeroSpace here instead risks a stale read if its own focus
  # tracking hasn't caught up with the OS notification yet.
  sketchybar --set $NAME label="$INFO" drawing=on
elif [ "$SENDER" = "display_change" ] || [ "$SENDER" = "system_woke" ]; then
  # Confirmed by testing: macOS fires display_change multiple times for a
  # single physical connect (it was already known to race on monitor
  # count -- turns out it also just fires repeatedly). Combined with the
  # lock below (which serializes, not deduplicates) and the trailing pass
  # further down (one scheduled per execution), a single hotplug was
  # triggering the full remove+rebuild cycle many times over ~15-20s --
  # visible as the bar repeatedly flashing/rebuilding. Debounce: each
  # invocation claims the latest-event token and waits a beat; if a newer
  # invocation claimed it in the meantime, this one bows out before even
  # touching the lock, so a burst of N raw events collapses into exactly
  # one actual rebuild (+ its one trailing pass), not up to 2N.
  DEBOUNCE_FILE="/tmp/sketchybar_rebuild_debounce"
  MY_TOKEN="$$_$(date +%s%N)"
  echo "$MY_TOKEN" > "$DEBOUNCE_FILE"
  sleep 0.6
  [ "$(cat "$DEBOUNCE_FILE" 2>/dev/null)" = "$MY_TOKEN" ] || exit 0

  # Confirmed by testing: sketchybar drops display-pinned items entirely
  # (not just their display association) on any monitor connect/disconnect
  # -- AND on plain sleep/wake with zero monitor changes, same symptom, no
  # display_change fires then since the monitor setup never actually
  # changed. Either way nothing re-ran items/spaces.sh afterwards -- the
  # workspace pills were just gone until the next full sketchybar reload.
  #
  # Confirmed by testing (two concurrent invocations of this exact branch,
  # launched together): display_change and system_woke can fire close
  # together -- e.g. waking the laptop while the external monitor is still
  # settling -- and each invocation's `--remove` + rebuild is not atomic.
  # Two overlapping runs step on each other and only one monitor's 9 pills
  # survive. Serialize with a lock so every run completes its full
  # remove-then-rebuild cycle before the next one starts; whichever ran
  # last leaves a consistent state either way.
  LOCK_DIR="/tmp/sketchybar_spaces_rebuild.lock"
  for _ in $(seq 1 50); do
    mkdir "$LOCK_DIR" 2>/dev/null && break
    sleep 0.1
  done
  trap 'rmdir "$LOCK_DIR" 2>/dev/null' EXIT

  # Confirmed by testing: right after a connect/disconnect, AeroSpace and
  # sketchybar don't always agree yet on the monitor count, and the two
  # can even briefly agree on the SAME WRONG count while both are still
  # mid-update (observed: a real disconnect left sketchybar's own display
  # list stale for longer than it took AeroSpace to settle, so a plain
  # "do the counts match" check passed on a transient false positive and
  # spaces.sh went on to build pills for a monitor that was already gone).
  # Require the count to also be unchanged from the previous poll --
  # i.e. actually stable, not just coincidentally equal -- before trusting
  # it. Capped generously since this only runs on the rare hotplug event.
  prev_sb_count=""
  for _ in $(seq 1 40); do
    sb_count="$(sketchybar --query displays | jq 'length')"
    as_count="$(aerospace list-monitors | wc -l | tr -d ' ')"
    [ "$sb_count" = "$as_count" ] && [ "$sb_count" = "$prev_sb_count" ] && break
    prev_sb_count="$sb_count"
    sleep 0.25
  done

  # Also rescue any now-unreachable AeroSpace workspace. Workspaces are
  # namespaced ws<monitor-id>_<n> (see ~/.config/aerospace/ws.sh) so each
  # monitor has its own 1-9; when a monitor disconnects, its workspaces
  # don't disappear, they just become stranded -- no pill is built for a
  # disconnected monitor's id, and ws.sh always targets the *focused*
  # monitor's id, so cmd+N can never land back on that namespace.
  "$HOME/.config/aerospace/rescue_orphans.sh"

  sketchybar --remove '/^space\..*/' --remove '/^spaces\..*/' > /dev/null 2>&1
  PLUGIN_DIR="$HOME/.config/sketchybar/plugins"
  # Colors are only ever exported into the transient bash process that runs
  # sketchybarrc at config-load time -- a plugin script like this one is a
  # fresh child spawned later by the daemon itself, which never inherited
  # them (confirmed by testing: pills rebuilt here came out with color 0x0
  # until colors.sh was re-sourced right here).
  source "$HOME/.config/sketchybar/colors.sh"
  source "$HOME/.config/sketchybar/items/spaces.sh"

  # Newly created items never ran their script yet, so the selected pill
  # wouldn't show as highlighted until the next real workspace change.
  # Re-trigger (not a global --update, which sketchybarrc itself warns is
  # too heavy to use outside of a fresh load) to force that initial state.
  sketchybar --trigger aerospace_workspace_change

  # Confirmed by testing, repeatedly: hotplug involves three independent
  # processes (WindowServer, AeroSpace, sketchybar) each settling on their
  # own schedule, and every settle-check added so far has eventually been
  # caught by some new way for it to pass on a still-wrong state (wrong
  # monitor count, same-wrong-count-twice, AeroSpace defaulting a new
  # monitor to someone else's workspace, ...). Rather than keep chasing
  # each new race one at a time, run this whole branch again a few seconds
  # later -- by then the OS has unambiguously finished, so this pass
  # corrects anything the first one got wrong. Safe to repeat: every step
  # above (settle-wait, rescue_orphans, remove+rebuild) is a no-op if the
  # state is already right.
  #
  # RETRY_PASS guards against this scheduling itself again: without it,
  # the follow-up run below hits this same branch and schedules ANOTHER
  # follow-up, forever -- an unbounded chain of background runs every
  # 2.5s, permanently, each one re-forcing rescue_orphans' workspace
  # resets on top of whatever the user has done since (confirmed: this
  # exact bug shipped once already and kept silently resetting monitors
  # back to their _1 workspace indefinitely after a single hotplug).
  # One bounded follow-up is enough -- it is not itself retried.
  if [ -z "$RETRY_PASS" ]; then
    ( sleep 2.5
      NAME="front_app" SENDER="display_change" RETRY_PASS=1 /bin/bash "$HOME/.config/sketchybar/plugins/front_app.sh"
    ) &
    disown
  fi
else
  # aerospace_workspace_change: the app may not have changed (so
  # front_app_switched wouldn't fire) even though we landed on a workspace
  # with no windows at all -- only this case needs to ask AeroSpace.
  APP="$(aerospace list-windows --focused --format '%{app-name}' 2>/dev/null)"
  if [ -z "$APP" ]; then
    sketchybar --set $NAME drawing=off
  else
    sketchybar --set $NAME label="$APP" drawing=on
  fi
fi
