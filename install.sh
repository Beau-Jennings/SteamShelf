#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PACKAGE_DIR="$SCRIPT_DIR/package"
METADATA_FILE="$PACKAGE_DIR/metadata.json"

DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}"
PLASMOID_DIR="$DATA_DIR/plasma/plasmoids"

echo "-------------------------------"
echo "    Steam Shelf Installing!    "
echo "          Please Wait...       "
echo "-------------------------------"
echo

if [[ "$EUID" -eq 0 ]]; then
    echo "ERROR: Do not run this installer as root or with sudo."
    exit 1
fi

if ! command -v python3 >/dev/null 2>&1; then
    echo "ERROR: Python 3 is required but is not installed."
    exit 1
fi

if ! command -v plasmashell >/dev/null 2>&1; then
    echo "ERROR: KDE Plasma was not detected."
    exit 1
fi

echo "[OK] Environment checks passed."                               

if ! python3 -c "import vdf" >/dev/null 2>&1; then
    echo "ERROR: The Python vdf module is required."
    echo "Please install it using your distribution's package manager."
    echo
    echo "Arch Linux:     sudo pacman -S python-vdf"
    echo "Debian/Ubuntu:  sudo apt install python3-vdf"
    echo
    echo "Once installed, run this installer again."
    exit 1
fi

echo "[OK] Python dependencies satisfied."

REQUIRED_FILES=(
    "metadata.json"
    "contents/ui/main.qml"
    "contents/ui/GameCase.qml"
    "contents/scripts/steam_library.py"
    "contents/scripts/appinfo_parser.py"
    "contents/images/expand.svg"
    "contents/images/collapse.svg"
)

for FILE in "${REQUIRED_FILES[@]}"; do
    if [[ ! -f "$PACKAGE_DIR/$FILE" ]]; then
        echo "ERROR: Missing required file: $FILE"
        exit 1
    fi
done

echo "[OK] Package files verified."

PLUGIN_ID="$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["KPlugin"]["Id"])' "$METADATA_FILE")"

PLUGIN_VERSION="$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["KPlugin"]["Version"])' "$METADATA_FILE")"

MIN_PLASMA_VERSION="$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["X-Plasma-API-Minimum-Version"])' "$METADATA_FILE")"

if [[ ! "$PLUGIN_ID" =~ ^[a-zA-Z0-9_-]+(\.[a-zA-Z0-9_-]+)+$ ]]; then
    echo "ERROR: Invalid plugin ID."
    exit 1
fi

INSTALL_DIR="$PLASMOID_DIR/$PLUGIN_ID"

echo "[OK] Package metadata loaded."
echo "Steam Shelf version: $PLUGIN_VERSION"

PLASMA_VERSION="$(plasmashell --version | awk '{print $2}')"

if [[ "$(printf '%s\n' "$MIN_PLASMA_VERSION" "$PLASMA_VERSION" | sort -V | head -n 1)" != "$MIN_PLASMA_VERSION" ]]; then
    echo "ERROR: Your KDE Plasma version is unsupported."
    echo "Installed version: $PLASMA_VERSION"
    echo "Minimum required: $MIN_PLASMA_VERSION"
    exit 1
fi

echo "KDE Plasma $PLASMA_VERSION is compatible."

# Locate the Qt 6 QML module directory.
QML_DIR=""

if command -v qtpaths6 >/dev/null 2>&1; then
    QML_DIR="$(qtpaths6 --query QT_INSTALL_QML 2>/dev/null || true)"
fi

if [[ -z "$QML_DIR" ]] && command -v qmake6 >/dev/null 2>&1; then
    QML_DIR="$(qmake6 -query QT_INSTALL_QML 2>/dev/null || true)"
fi

# Verify that Plasma5Support is available.
PLASMA_SUPPORT_MODULE="org/kde/plasma/plasma5support/qmldir"
PLASMA_SUPPORT_FOUND=""

if [[ -n "$QML_DIR" && -f "$QML_DIR/$PLASMA_SUPPORT_MODULE" ]]; then
    PLASMA_SUPPORT_FOUND="$QML_DIR/$PLASMA_SUPPORT_MODULE"
else
    PLASMA_SUPPORT_FOUND="$(find /usr/lib /usr/lib64 /usr/local/lib \
        -path "*/$PLASMA_SUPPORT_MODULE" \
        -print -quit 2>/dev/null || true)"
fi

if [[ -n "$PLASMA_SUPPORT_FOUND" ]]; then
    echo "[OK] Plasma5Support dependency verified."
else
    echo "WARNING: Plasma5Support could not be verified."
    echo "Steam Shelf requires Plasma5Support to load games."
    echo "Please ensure it is installed on your system."
fi

if [[ -d "$INSTALL_DIR" ]]; then
    INSTALL_MODE="update"
    echo "[OK] Existing Steam Shelf installation detected."
    echo "Preparing to update Steam Shelf..."
else
    INSTALL_MODE="install"
    echo "[OK] No existing installation detected."
    echo "Preparing a fresh installation..."
fi

echo "Installation directory: $INSTALL_DIR"
echo

mkdir -p "$PLASMOID_DIR"

STAGING_DIR="$(mktemp -d "$PLASMOID_DIR/.steamshelf-install.XXXXXX")"

trap 'rm -rf -- "$STAGING_DIR"' EXIT

echo "Preparing Steam Shelf package..."

cp -a "$PACKAGE_DIR/." "$STAGING_DIR/"

find "$STAGING_DIR" -type d -name "__pycache__" -prune -exec rm -rf {} +
find "$STAGING_DIR" -type f -name "*.pyc" -delete

echo "[OK] Installation files prepared."

BACKUP_DIR=""

if [[ "$INSTALL_MODE" == "update" ]]; then
    echo "Backing up existing installation..."

    BACKUP_DIR="$(mktemp -d "$PLASMOID_DIR/.steamshelf-backup.XXXXXX")"

    mv -- "$INSTALL_DIR" "$BACKUP_DIR/package"

    echo "[OK] Existing installation backed up."
fi

echo "Installing Steam Shelf..."

if ! mv -T -- "$STAGING_DIR" "$INSTALL_DIR"; then
    echo "ERROR: Installation failed."

    if [[ -n "$BACKUP_DIR" ]]; then
        echo "Restoring previous installation..."

        if mv -T -- "$BACKUP_DIR/package" "$INSTALL_DIR"; then
            rmdir -- "$BACKUP_DIR"
            echo "[OK] Previous installation restored."
        else
            echo "ERROR: Automatic recovery failed."
            echo "Backup location: $BACKUP_DIR/package"
        fi
    fi

    exit 1
fi

if [[ -n "$BACKUP_DIR" ]]; then
    rm -rf -- "$BACKUP_DIR"
fi

echo "Steam Shelf files installed successfully."


echo
echo "================================"
if [[ "$INSTALL_MODE" == "update" ]]; then
    echo " Steam Shelf Update Complete!"
else
    echo " Steam Shelf Installation Complete!"
fi
echo "================================"
echo
echo "Version: $PLUGIN_VERSION"
echo
echo "To add Steam Shelf to your desktop:"
echo "  1. Right-click your desktop."
echo "  2. Select Enter Edit Mode."
echo "  3. Select Add Widgets."
echo "  4. Search for Steam Shelf."
echo "  5. Drag Steam Shelf onto your desktop."
echo
echo "If updating, you may need to log out"
echo "and back in to apply the changes."
