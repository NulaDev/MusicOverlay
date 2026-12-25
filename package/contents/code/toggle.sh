#!/bin/sh
# Sends a command to the running Music overlay widget. Bind it to a KDE shortcut:
#   System Settings → Keyboard → Shortcuts → Add New → Command or Script
# Usage: toggle.sh [toggle|panel|play-pause|next|previous]   (default: toggle)
fifo="${XDG_RUNTIME_DIR:-/tmp}/musicoverlay.fifo"
[ -p "$fifo" ] || { echo "Music overlay widget is not running" >&2; exit 1; }
# timeout: never hang if the widget isn't listening right now
timeout 1 sh -c 'printf "%s\n" "$1" > "$2"' _ "${1:-toggle}" "$fifo"
