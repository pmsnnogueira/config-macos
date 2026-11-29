#!/bin/bash
# Run on every monitor connect/disconnect (triggered from sketchybar's
# display_change event, see sketchybar/plugins/front_app.sh).
#
# Workspaces are namespaced ws<monitor-id>_<n> (see ws.sh) so each monitor
# gets its own independent 1-9. Per user decision: whenever more than one
# monitor is connected, every window should live on the PRIMARY monitor --
# the other monitor(s) still get their own 9 pills (built by spaces.sh
# regardless of whether anything lives there), just empty. This also covers
# the old "orphan" case for free: a workspace whose monitor-id is no longer
# connected at all is, by definition, not the primary's own id either, so
# it gets funneled the same way.
#
# Confirmed by testing: unplugging the external display left ws2_* full of
# live windows with no pill and no keybinding back to them (ws.sh always
# targets the *focused* monitor's id, so cmd+N can never reach a namespace
# whose monitor isn't connected). Funneling everything onto the primary's
# namespace keeps cmd+N reachable no matter what gets plugged/unplugged.
#
# Primary detection: AeroSpace exposes %{monitor-is-main} directly -- no
# need for system_profiler name-matching, which is what the first version
# of this script used and which is exactly what broke it: system_profiler
# calls the built-in panel "Color LCD" while AeroSpace calls it "Built-in
# Retina Display", so the name lookup always failed for the single-monitor
# (laptop-only) case, silently falling through to an unrelated fallback
# and leaving every window stranded on the disconnected external's ws2_*
# namespace -- unreachable by cmd+N, which only ever targets the *focused*
# (i.e. the only remaining) monitor's own id.

PRIMARY_ID="$(aerospace list-monitors --format '%{monitor-id}|%{monitor-is-main}' 2>/dev/null |
  awk -F'|' '$2=="true"{print $1; exit}')"

# Belt-and-suspenders: if AeroSpace ever fails to report a main monitor,
# fall back to "first connected" rather than doing nothing.
[ -z "$PRIMARY_ID" ] && PRIMARY_ID="$(aerospace list-monitors --format '%{monitor-id}' 2>/dev/null | head -1)"
[ -z "$PRIMARY_ID" ] && exit 0

# Confirmed by testing: a monitor can briefly end up with no ws<mid>_<n>
# workspace actually visible on it (e.g. right when it reappears, before
# anything has summoned one of our namespaced workspaces there yet) -- a
# plain AeroSpace default/leftover workspace (observed: one literally
# named "1", pre-dating this namespacing scheme) is visible instead. Any
# window opened in that gap lands on that non-namespaced workspace; the
# moment cmd+N is pressed and ws.sh summons a real ws<mid>_<n> elsewhere,
# that window is left behind on a workspace with no pill and no keybind
# back to it -- gone for good as far as the user can tell. Sweep every
# workspace that *isn't* a current ws<N>_<n> (whether its N belongs to a
# disconnected monitor, or it doesn't match the pattern at all) into the
# primary, same as the disconnected-monitor case below.
aerospace list-workspaces --all 2>/dev/null | while read -r ws; do
  case "$ws" in
    ws*_*)
      rest="${ws#ws}"
      mid="${rest%%_*}"
      n="${rest#*_}"
      # already on the primary's own namespace -- nothing to funnel
      [ "$mid" = "$PRIMARY_ID" ] && continue
      target="ws${PRIMARY_ID}_${n}"
      ;;
    *)
      # doesn't match our ws<N>_<n> convention at all (stray/default
      # AeroSpace workspace) -- no numbered slot to preserve, bundle it
      # onto the primary's pill 1 rather than lose it.
      target="ws${PRIMARY_ID}_1"
      ;;
  esac

  aerospace list-windows --workspace "$ws" --format '%{window-id}' 2>/dev/null |
    while read -r winid; do
      [ -z "$winid" ] && continue
      aerospace move-node-to-workspace --window-id "$winid" "$target" 2>/dev/null
    done
done

# Close the gap itself, not just its symptom: make sure every currently
# connected monitor is actually showing one of ITS OWN ws<mid>_<n>
# workspaces (not a default/leftover one) before anything else can get
# created on it.
aerospace list-monitors --format '%{monitor-id}' 2>/dev/null | while read -r mid; do
  [ -z "$mid" ] && continue
  visible="$(aerospace list-workspaces --monitor "$mid" --visible 2>/dev/null)"
  case "$visible" in
    "ws${mid}_"*) continue ;;
  esac
  aerospace focus-monitor "$mid" 2>/dev/null
  # Known AeroSpace/macOS bug (nikitabobko/AeroSpace#101, #229, see ws.sh)
  # can land a freshly summoned workspace on the wrong monitor -- same
  # double-summon workaround as ws.sh.
  aerospace summon-workspace "ws${mid}_1" 2>/dev/null
  aerospace summon-workspace "ws${mid}_1" 2>/dev/null
done
