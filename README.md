# Steam Shelf

Steam Shelf is a KDE Plasma 6 desktop widget that displays your installed Steam games as physical-style game cases on a virtual bookshelf.

**Developer:** Redalthazar  
**Current version:** 0.0.1  
**Development status:** Alpha

## Features

- Automatic discovery of installed Steam games and demos.
- Support for multiple Steam library locations and storage drives.
- Support for Steam AppInfo v41 and v42 metadata formats.
- Automatic game cover and icon retrieval from Steam's local cache.
- Interactive game cases with animated hover effects.
- Direct game launching through Steam.
- Dynamic shelf expansion based on library size and widget width.
- Collapsible shelves.
- Automatic library refresh and manual refresh controls.

## Requirements

- Linux
- KDE Plasma 6.0 or newer
- Plasma5Support
- Python 3
- Python `vdf` module
- Steam

### Python Dependency

If the Python `vdf` module is missing, install it using your distribution's package manager.

**Arch Linux / Garuda Linux:**

```bash
sudo pacman -S python-vdf
```

**Debian / Ubuntu (where available):**

```bash
sudo apt install python3-vdf
```

## Installation

Clone the repository:

```bash
git clone https://github.com/Beau-Jennings/SteamShelf.git
cd SteamShelf
```

Run the installer:

```bash
chmod +x install.sh
./install.sh
```

The installer automatically checks dependencies, validates package files, and installs Steam Shelf into your user-level Plasma widget directory.

Do not run the installer with `sudo`.

## Adding Steam Shelf to Your Desktop

1. Right-click your desktop.
2. Select **Enter Edit Mode**.
3. Select **Add Widgets**.
4. Search for **Steam Shelf**.
5. Drag Steam Shelf onto your desktop.

## Updating

From your existing Steam Shelf repository directory, run:

```bash
git pull
./install.sh
```

The installer automatically detects existing installations and creates a temporary backup before replacing the installed package. If package replacement fails, it attempts to restore the previous installation.

You may need to log out and back in for changes to take effect.

## Compatibility

Steam Shelf has been developed and tested on Garuda Linux with KDE Plasma 6.

Compatibility with other Linux distributions is currently undergoing testing. Backward compatibility with Steam AppInfo v41 has been retained but has not been retested following the v42 update.

## Planned Features

- Screen boundary locking.
- Automatic vertical scrolling.
- Custom shelf themes.
- Invisible shelf theme.

## Development Status

Steam Shelf is currently in alpha development. Bugs, incomplete features, and visual inconsistencies may occur.

Bug reports and feedback are welcome through the GitHub Issues page.

## Disclaimer

Steam Shelf is an independent project and is not affiliated with Valve Corporation or KDE.
