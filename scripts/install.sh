#!/usr/bin/env bash
# Distro-agnostic isolated install for fprintd only.
# Does NOT overwrite your system's libfprint package, PAM settings, or enrolled prints.
set -euo pipefail

if [[ "$(id -u)" -ne 0 ]]; then
    echo "Please run as root: sudo $0" >&2
    exit 1
fi

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SO_PATH="$ROOT_DIR/build/libfprint/libfprint-2.so.2"

if [[ ! -f "$SO_PATH" ]]; then
    echo "Built library not found at $SO_PATH. Run ./scripts/build.sh first." >&2
    exit 1
fi

LIBDIR="/usr/local/lib/elan-0c6e-pressmatch"
DROPIN="/etc/systemd/system/fprintd.service.d/60-elan-0c6e-pressmatch.conf"

install -Dpm 0755 "$SO_PATH" "$LIBDIR/libfprint-2.so.2"
install -dm 0755 "$(dirname "$DROPIN")"
cat > "$DROPIN" <<EOF
[Service]
Environment="LD_LIBRARY_PATH=$LIBDIR"
EOF

if command -v restorecon >/dev/null 2>&1; then
    restorecon -RF "$LIBDIR" "$DROPIN" || true
fi

systemctl daemon-reload
systemctl restart fprintd

echo "Verifying fprintd sees the sensor in press mode..."
if command -v busctl >/dev/null 2>&1; then
    busctl --system get-property net.reactivated.Fprint /net/reactivated/Fprint/Device/0 net.reactivated.Fprint.Device name || true
    busctl --system get-property net.reactivated.Fprint /net/reactivated/Fprint/Device/0 net.reactivated.Fprint.Device scan-type || true
fi

echo
echo "Installed cleanly into $LIBDIR (isolated to fprintd.service)."
echo "Next: enroll your finger with 'fprintd-enroll' (24 touches) or GNOME Settings."
