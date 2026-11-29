#!/bin/bash

# ==========================================
# DARK FLOATING THEME
# Same floating-pill layout as light.sh, just a dark color palette.
# ==========================================

# Color Palette
export BLACK=0xff181926
export WHITE=0xffcad3f5
export RED=0xffed8796
export GREEN=0xffa6da95
export BLUE=0xff8aadf4
export YELLOW=0xffeed49f
export ORANGE=0xfff5a97f
export MAGENTA=0xffc6a0f6
export GREY=0xff939ab7
export TRANSPARENT=0x00000000

# General bar colors
# The bar itself is invisible (see BAR_ARGS below) — BACKGROUND_1 is the
# actual "floating pill" color drawn behind each item/group.
export BAR_COLOR=$TRANSPARENT
export ICON_COLOR=$WHITE # Color of all icons
export LABEL_COLOR=$WHITE # Color of all labels
export BACKGROUND_1=0xE6181926
export BACKGROUND_2=0x1FFFFFFF

export POPUP_BACKGROUND_COLOR=0xF2181926
export POPUP_BORDER_COLOR=0x30FFFFFF

export SHADOW_COLOR=$BLACK

# Whether standalone items (apple, front_app, calendar, battery, volume...)
# draw their own floating pill.
export ITEM_PILL_DRAWING="on"

# Corner radius of the selected-space highlight pill (label.background, height=26)
export SPACE_LABEL_RADIUS=13

# Symmetric icon/label padding for icon-only or label-only items (apple logo,
# front_app) so they sit centered in their pill instead of inheriting the
# icon+label asymmetric padding meant for icon+label combos.
export ICON_ONLY_PADDING=12
export LABEL_ONLY_PADDING=12

# Gap between separate floating pills (outer item padding). Every standalone
# item/bracket should use this on both sides so all inter-pill gaps match.
export PILL_GAP=8

# Bar shape/behaviour — the bar container is fully transparent, so only the
# individual item/bracket pills are visible, giving the "floating islands" look.
BAR_ARGS=(
  position=top
  height=38
  margin=0
  y_offset=5
  corner_radius=19
  blur_radius=0
  color=$BAR_COLOR
  border_width=0
  shadow=off
  sticky=on
  notch_width=0
  padding_right=2
  padding_left=2
)

# Default item typography/spacing
DEFAULT_ARGS=(
  updates=when_shown
  icon.font="SF Pro:Medium:13.0"
  icon.color=$ICON_COLOR
  icon.padding_left=12
  icon.padding_right=6
  label.font="SF Pro:Regular:12.0"
  label.color=$LABEL_COLOR
  label.padding_left=4
  label.padding_right=12
  padding_right=8
  padding_left=8
  background.height=30
  background.corner_radius=15
  popup.background.border_width=1
  popup.background.corner_radius=15
  popup.background.border_color=$POPUP_BORDER_COLOR
  popup.background.color=$POPUP_BACKGROUND_COLOR
  popup.blur_radius=20
  popup.background.shadow.drawing=on
)
