#!/usr/bin/env bash
# Optional GNOME Shell 51 fingerprint overlay extension installer.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
UUID="parmak-gostergesi@local"
DEST="$HOME/.local/share/gnome-shell/extensions/$UUID"
APP_DIR="$HOME/.local/share/applications"

mkdir -p "$(dirname "$DEST")" "$APP_DIR"
rm -rf "$DEST"
cp -a "$HERE/$UUID" "$DEST"
chmod +x "$DEST/konum-ayarla.py"

cat > "$APP_DIR/local.parmakgostergesi.Konum.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Fingerprint Overlay Position
Comment=Adjust position and size of the fingerprint overlay window
Exec=/usr/bin/python3 $DEST/konum-ayarla.py
Icon=auth-fingerprint-symbolic
Categories=Settings;
EOF

if command -v gnome-extensions >/dev/null 2>&1; then
    gnome-extensions enable "$UUID" || true
fi

echo "Installed $UUID to $DEST."
echo "Log out and log back in once so GNOME Shell loads the extension."
echo "Use the 'Fingerprint Overlay Position' app to align the window with your physical sensor."
