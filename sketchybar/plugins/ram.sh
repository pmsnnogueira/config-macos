#!/bin/bash

PAGE_SIZE=$(sysctl -n hw.pagesize)
TOTAL_MEM=$(sysctl -n hw.memsize)

read -r ACTIVE WIRED <<< "$(vm_stat | awk '
  /Pages active/                  { active = $3 }
  /Pages wired down/               { wired = $4 }
  END {
    gsub(/\./, "", active)
    gsub(/\./, "", wired)
    print active, wired
  }
')"

USED_BYTES=$(( (ACTIVE + WIRED) * PAGE_SIZE ))
PERCENT=$(( USED_BYTES * 100 / TOTAL_MEM ))

sketchybar --set "$NAME" label="${PERCENT}%"
