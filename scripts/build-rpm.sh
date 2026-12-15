#!/usr/bin/env bash
# Package the built libfprint-2.so.2 into an isolated Fedora RPM.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SO_PATH="$ROOT_DIR/build/libfprint/libfprint-2.so.2"

if [[ ! -f "$SO_PATH" ]]; then
    echo "Built library not found at $SO_PATH. Run ./scripts/build.sh first." >&2
    exit 1
fi

RPM_TOP="$ROOT_DIR/rpm"
DIST_DIR="$ROOT_DIR/dist"
mkdir -p "$RPM_TOP/SOURCES" "$DIST_DIR"

cp "$SO_PATH" "$RPM_TOP/SOURCES/libfprint-2.so.2"
cp "$ROOT_DIR/COPYING" "$RPM_TOP/SOURCES/COPYING"
cp "$ROOT_DIR/packaging/60-elan-0c6e-pressmatch.conf" "$RPM_TOP/SOURCES/"

rpmbuild -bb --define "_topdir $RPM_TOP" "$ROOT_DIR/packaging/elan-0c6e-pressmatch.spec"
cp "$RPM_TOP"/RPMS/x86_64/elan-0c6e-pressmatch-*.rpm "$DIST_DIR/"

echo
echo "RPM created in $DIST_DIR:"
ls -lh "$DIST_DIR"/elan-0c6e-pressmatch-*.rpm
