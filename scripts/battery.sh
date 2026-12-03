#!/bin/sh
# Show the MacBook battery charge level and status.
#
# Reads from sysfs; the battery is usually BAT0. Falls back gracefully if
# no battery is found (e.g. running on a desktop / with battery removed).
#
# Usage:
#   ./battery.sh          # one-line summary: percentage + status
#   ./battery.sh -v       # verbose: full charge_now / charge_full and status

set -eu

BAT=/sys/class/power_supply/BAT0

if [ ! -d "$BAT" ]; then
    echo "no battery found at $BAT" >&2
    exit 1
fi

status=$(cat "$BAT/status" 2>/dev/null || echo "unknown")
charge_now=$(cat "$BAT/charge_now" 2>/dev/null || cat "$BAT/energy_now" 2>/dev/null || echo 0)
charge_full=$(cat "$BAT/charge_full" 2>/dev/null || cat "$BAT/energy_full" 2>/dev/null || echo 1)

# Avoid divide-by-zero; compute integer percentage.
if [ "$charge_full" -gt 0 ]; then
    pct=$(( charge_now * 100 / charge_full ))
else
    pct=0
fi

if [ "${1:-}" = "-v" ]; then
    echo "status:      $status"
    echo "charge_now:  $charge_now"
    echo "charge_full: $charge_full"
    echo "percentage:  $pct%"
else
    echo "battery: $pct% ($status)"
fi
