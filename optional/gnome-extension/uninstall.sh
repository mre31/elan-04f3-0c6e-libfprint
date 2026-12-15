#!/usr/bin/env bash
# Remove the optional GNOME Shell 51 fingerprint overlay extension.
set -euo pipefail

UUID="parmak-gostergesi@local"
if command -v gnome-extensions >/dev/null 2>&1; then
    gnome-extensions disable "$UUID" || true
fi

rm -rf "$HOME/.local/share/gnome-shell/extensions/$UUID"
rm -f "$HOME/.local/share/applications/local.parmakgostergesi.Konum.desktop"

echo "Removed $UUID. Log out and back in if it was still active in the current session."
