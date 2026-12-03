#!/bin/sh
# Control the MacBook (A1708) display backlight.
#
# The working control path on this machine is acpi_video0; the equivalent
# of "echo <v> | sudo tee /sys/class/backlight/acpi_video0/brightness".
#
# Usage:
#   sudo ./brightness.sh off        # blank the screen (write 0)
#   sudo ./brightness.sh on         # full brightness (write max)
#   sudo ./brightness.sh 8          # set an explicit value (0..max)
#   ./brightness.sh                 # show current / max (no sudo needed)

set -eu

BRIGHTNESS_FILE=/sys/class/backlight/acpi_video0/brightness
MAX_FILE=/sys/class/backlight/acpi_video0/max_brightness

if [ ! -f "$BRIGHTNESS_FILE" ]; then
    echo "error: $BRIGHTNESS_FILE not found (no acpi_video0 backlight)" >&2
    exit 1
fi

max=$(cat "$MAX_FILE")

case "${1:-}" in
    off)
        value=0
        ;;
    on|full)
        value=$max
        ;;
    '')
        echo "current: $(cat "$BRIGHTNESS_FILE") / max: $max"
        exit 0
        ;;
    *)
        value=$1
        ;;
esac

case "$value" in
    ''|*[!0-9]*)
        echo "error: brightness must be a number (0..$max), 'off', or 'on'" >&2
        exit 1
        ;;
esac

if [ "$value" -gt "$max" ]; then
    echo "error: $value exceeds max brightness $max" >&2
    exit 1
fi

if [ "$(id -u)" -ne 0 ]; then
    echo "error: writing brightness requires root. Re-run with sudo." >&2
    exit 1
fi

echo "$value" > "$BRIGHTNESS_FILE"
echo "brightness set to $value (max $max)"
