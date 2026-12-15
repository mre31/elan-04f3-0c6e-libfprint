#!/usr/bin/env bash
# Cleanly remove the isolated ELAN 04f3:0c6e PressMatch driver and revert fprintd
# to the distribution's stock libfprint. Existing enrolled prints are not deleted.
set -euo pipefail

if [[ "$(id -u)" -ne 0 ]]; then
    echo "Please run as root: sudo $0" >&2
    exit 1
fi

if command -v rpm >/dev/null 2>&1 && rpm -q elan-0c6e-pressmatch >/dev/null 2>&1; then
    rpm -e elan-0c6e-pressmatch
fi

rm -f /etc/systemd/system/fprintd.service.d/60-elan-0c6e-pressmatch.conf
rmdir /etc/systemd/system/fprintd.service.d 2>/dev/null || true
rm -rf /usr/local/lib/elan-0c6e-pressmatch

systemctl daemon-reload
systemctl restart fprintd || true

echo "Removed isolated PressMatch backend. fprintd is now using the stock system libfprint."
