#!/usr/bin/env bash
# Build an isolated libfprint-2.so.2 with the ELAN 04f3:0c6e PressMatch 4.1-2 driver.
# Usage:
#   ./scripts/build.sh [--version 1.94.100] [--tarball /path/to/libfprint.tar.gz]
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LIBFPRINT_VERSION="1.94.100"
TARBALL=""
JOBS="$(nproc 2>/dev/null || echo 4)"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --version) LIBFPRINT_VERSION="$2"; shift 2 ;;
        --tarball) TARBALL="$2"; shift 2 ;;
        -j|--jobs) JOBS="$2"; shift 2 ;;
        -h|--help)
            sed -n '2,5p' "$0"
            exit 0
            ;;
        *) echo "Unknown argument: $1" >&2; exit 1 ;;
    esac
done

SRC_DIR="$ROOT_DIR/src"
BUILD_DIR="$ROOT_DIR/build"

if [[ ! -d "$SRC_DIR/libfprint/drivers" ]]; then
    if [[ -z "$TARBALL" ]]; then
        TARBALL="$ROOT_DIR/libfprint-v${LIBFPRINT_VERSION}.tar.gz"
        if [[ ! -f "$TARBALL" ]]; then
            URL="https://gitlab.freedesktop.org/libfprint/libfprint/-/archive/v${LIBFPRINT_VERSION}/libfprint-v${LIBFPRINT_VERSION}.tar.gz"
            echo "Downloading libfprint v${LIBFPRINT_VERSION}..."
            curl -fL --retry 3 -o "$TARBALL.tmp" "$URL"
            mv "$TARBALL.tmp" "$TARBALL"
        fi
    fi
    echo "Extracting $(basename "$TARBALL") into src/..."
    rm -rf "$SRC_DIR"
    mkdir -p "$SRC_DIR"
    tar -xf "$TARBALL" --strip-components=1 -C "$SRC_DIR"
fi

echo "Integrating ELAN 04f3:0c6e PressMatch 4.1-2 driver into libfprint source..."
cp "$ROOT_DIR"/driver/elanpress*.c "$ROOT_DIR"/driver/elanpress*.h "$SRC_DIR/libfprint/drivers/"

python3 - "$SRC_DIR" <<'PY'
from pathlib import Path
import sys

src = Path(sys.argv[1])

def ensure_replace(path: Path, old: str, new: str) -> None:
    text = path.read_text()
    if new in text:
        return
    if old not in text:
        raise SystemExit(f"Expected anchor not found in {path}: {old!r}")
    path.write_text(text.replace(old, new, 1))

ensure_replace(
    src / "meson.build",
    "    'elan': { 'endian_dependent': true },",
    "    'elan': { 'endian_dependent': true },\n    'elanpress': { 'endian_dependent': true },",
)
ensure_replace(
    src / "libfprint/meson.build",
    "    'elan' : files('drivers/elan.c'),",
    "    'elan' : files('drivers/elan.c'),\n"
    "    'elanpress' : files('drivers/elanpress.c', 'drivers/elanpress-match.c', 'drivers/elanpress-sift.c'),",
)

# Remove 0x0c6e from the stock swipe-mode elan driver so elanpress claims it exclusively.
elan_h = src / "libfprint/drivers/elan.h"
filtered = "".join(line for line in elan_h.read_text().splitlines(True) if "0x0c6e" not in line)
elan_h.write_text(filtered)
PY

if [[ ! -f "$BUILD_DIR/build.ninja" ]]; then
    echo "Configuring Meson build..."
    meson setup "$BUILD_DIR" "$SRC_DIR" \
        --prefix=/usr \
        --buildtype=release \
        -Ddoc=false \
        -Dinstalled-tests=false
fi

echo "Compiling with ninja (-j${JOBS})..."
ninja -C "$BUILD_DIR" -j"$JOBS"

echo "Verifying supported device table..."
"$BUILD_DIR/libfprint/fprint-list-supported-devices" | grep -i '04f3:0c6e'
echo
echo "Build complete: $BUILD_DIR/libfprint/libfprint-2.so.2"
