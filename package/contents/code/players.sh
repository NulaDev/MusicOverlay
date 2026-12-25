#!/bin/sh
# Lists running MPRIS players, one per line:
#   busname|#|Identity|#|DesktopEntry|#|IconName
# Electron apps (Pear Desktop / YouTube Music, Discord, ...) all register as
# "chromium.instanceNNN", so Identity/DesktopEntry are what tell them apart.

prop() {
    busctl --user get-property "org.mpris.MediaPlayer2.$1" /org/mpris/MediaPlayer2 \
        org.mpris.MediaPlayer2 "$2" 2>/dev/null | sed -n 's/^s "\(.*\)"$/\1/p'
}

icon_of() { sed -n 's/^Icon=//p' "$1" | head -n 1; }

playerctl -l 2>/dev/null | while IFS= read -r p; do
    [ -z "$p" ] && continue
    id=$(prop "$p" Identity)
    de=$(prop "$p" DesktopEntry)
    icon=""
    for key in "$de" "$id"; do
        [ -z "$key" ] && continue
        short=${key##*.}                         # com.github.th-ch.youtube-music -> youtube-music
        for dir in \
            "$HOME/.local/share/applications" \
            "/usr/share/applications" \
            "$HOME/.local/share/flatpak/exports/share/applications" \
            "/var/lib/flatpak/exports/share/applications"
        do
            [ -d "$dir" ] || continue
            for f in "$dir/$key.desktop" "$dir/$short.desktop"; do
                [ -f "$f" ] && { icon=$(icon_of "$f"); break 3; }
            done
            # Electron apps: match the window class written in the .desktop file
            f=$(grep -liF "StartupWMClass=$key" "$dir"/*.desktop 2>/dev/null | head -n 1)
            [ -n "$f" ] && { icon=$(icon_of "$f"); break 2; }
        done
    done
    [ -z "$icon" ] && icon="$de"
    printf '%s|#|%s|#|%s|#|%s\n' "$p" "$id" "$de" "$icon"
done
