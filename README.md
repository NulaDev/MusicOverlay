# Music overlay

A KDE Plasma 6 widget that shows the current song on top of fullscreen apps and games.

<img src="screenshots/MusicOverlay.png" alt="MusicOverlay screenshot" width="347">

## Features

- Song title, artist, album art and progress in any corner of the screen
- Shows only while music plays or a fullscreen app is focused, if you want
- Follows any player, or only the ones you choose, in order of priority
- Colors from the album art, or your own
- Click-through by default, so it doesn't get in the way of a game
- Control card with playback buttons
- Keyboard shortcut to show or hide it: the widget's settings give you the command to use

## Requirements

- KDE Plasma 6. Showing it above fullscreen apps works best on Wayland.
- `playerctl`
- `layer-shell-qt`, which Plasma normally installs
- `busctl` from systemd, used to recognise players by name

On Arch-based distributions:

```sh
sudo pacman -S --needed playerctl
```

## Install

```sh
git clone https://github.com/NulaDev/MusicOverlay.git
cd MusicOverlay
kpackagetool6 --type Plasma/Applet --install package
```

Then right-click your panel or desktop, choose **Add or Manage Widgets…**, and search for **Music overlay**.

To update, run `git pull`, then the same command with `--upgrade` instead of `--install`, and log out and back in.

To remove it:

```sh
kpackagetool6 --type Plasma/Applet --remove local.musicoverlay
```

## License

GPL-2.0-or-later. See [LICENSE](LICENSE).
