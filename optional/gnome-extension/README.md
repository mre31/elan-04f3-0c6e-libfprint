# Optional GNOME Shell 51 Fingerprint Overlay Extension

> **Completely optional.** The ELAN `04f3:0c6e` driver works standalone with any desktop environment, PAM, `sudo`, Polkit, and `fprintd`. Install this only if you want a visual overlay on GNOME 51.

## What It Does
- Shows a pure-black window rising smoothly from the bottom edge of the screen (ideal for OLED panels with the fingerprint sensor built into the power key/keyboard below the display) whenever `fprintd` waits for a touch.
- Works everywhere: **lock screen** (instantaneous — bypasses GNOME's 500 ms `FINGERPRINT_READY_TIMEOUT_MS` delay), **Polkit dialogs**, **terminal `sudo`**, `fprintd-verify`, and **fingerprint enrollment**.
- Purely visual: passively listens to `net.reactivated.Fprint.Device` D-Bus signals without waking `fprintd`, never blocks mouse/keyboard input (`reactive: false`), and never accesses real biometric data (the rendered fingerprint graphic is a synthetic SVG icon).
- Includes an interactive GTK4 placement tool (`konum-ayarla.py`) to drag/scale the window so it aligns directly above your laptop's physical sensor. Settings are saved to `~/.config/parmak-gostergesi/konum.json` and reloaded on every trigger.

## Requirements
- **GNOME Shell 51** (uses private lock-screen actors `_authIndicatorButton`, `_adjustment`, `_stack`; bump `shell-version` in `metadata.json` and re-verify on future GNOME releases).
- Python 3 + GTK4 + PyGObject + NumPy + PyCairo + Pillow (only needed for the placement tool / regenerating `iz.png` from `iz.svg`).

## Install
```bash
./install.sh
```
Log out and log back in once so GNOME Shell loads the extension.

To customize position and size, launch **Fingerprint Overlay Position** from your app launcher (or run `python3 ~/.local/share/gnome-shell/extensions/parmak-gostergesi@local/konum-ayarla.py`).

## Uninstall
```bash
./uninstall.sh
```
