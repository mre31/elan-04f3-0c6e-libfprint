# ELAN `04f3:0c6e` Press-Mode `libfprint` Driver (PressMatch 4.1-2)

A clean, isolated, press-mode `libfprint` backend for the **ELAN `04f3:0c6e` (`150 × 52` px)** capacitive touch fingerprint sensor on Linux (tested on **ASUS Zenbook UX3402ZA**, firmware `8.00` / `0x0800`, Fedora 45, `libfprint 1.94.100`).

Built on [Alexander-Ettl/pressmatch-linux](https://github.com/Alexander-Ettl/pressmatch-linux) (`v4.1`, commit `b97723a4`) with targeted accuracy, reliability, and security refinements (`4.1-2`), packaged cleanly so it **never overwrites your distribution's system `libfprint`**.

---

## Why Stock `libfprint` Fails on `04f3:0c6e`

In upstream `libfprint` (tested through `v1.94.100`), USB ID `04f3:0c6e` is mapped to the legacy swipe-mode `elan` driver:

- Reports `scan-type = swipe` even though `04f3:0c6e` is a stationary touch (`press`) sensor built into the power button.
- Attempts to stitch 7–30 sequential swipe frames capped at 50 rows, producing unusable minutiae on a small `150 × 52` stationary capture.
- Triggers intermittent USB protocol errors during enrollment and verification.

Simply changing the UI prompt from "swipe" to "touch" does not fix the underlying capture and matching pipeline.

---

## What This Driver Changes (`PressMatch 4.1-2`)

Starting from upstream PressMatch `4.1` (mosaic SIFT + ZNCC press matching), this driver applies the following modifications for `04f3:0c6e`:

1. **24-image mosaic enrollment (no premature stop):** Raised the enrollment cap from 16 to 24 frames and removed early termination so the mosaic covers more of the fingertip. On live hardware, connected mosaic images increased from **6** (at the old stop point, stage 13) to **20** (at stage 24).
2. **Dynamic touch-settle frame selection:** If sensor coverage is still increasing after the initial 200 ms settle delay, waits up to an additional 200 ms and matches a **single** best-settled frame (matching thresholds remain untouched).
3. **Partial-touch centering prompt (`<30%` coverage):** Rejects severely partial touches before matching and emits a standard `fprintd` center-finger retry status instead of silently burning an auth attempt as `verify-no-match`.
4. **Verified background frame capture:** Rejects background calibration frames captured while a finger is already resting on the sensor and retakes cleanly.
5. **Enrollment coordinate-frame bug fix:** Fixed a frame-coordinate mismatch in upstream enrollment mosaic overlap checks (observed in 680 of 833 offline checks).
6. **Live-capture-only & isolated installation:** Removed boot/wake pre-capture auto-login and file telemetry; uses its own driver ID (`elanpresspm412`) and loads exclusively inside `fprintd.service` via a systemd `LD_LIBRARY_PATH` drop-in. Does not modify PAM, SELinux policy, udev rules, system `libfprint`, or existing enrollments.

---

## Benchmark & Test Results

### 1. Live Hardware Results (`ELAN 04f3:0c6e`, Fedora 45)

With `4.1-2`'s **24-image mosaic enrollment** and dynamic settle capture, first-touch recognition is highly reliable in both controlled testing and everyday desktop/lock-screen use (`sudo`, Polkit, lock screen) with virtually no false rejects under normal placement:

| Metric | PressMatch `4.1-1` *(≤16 enroll)* | PressMatch `4.1-2` *(24 enroll)* |
|---|---:|---:|
| Enrolled images | up to 16 (early stop) | **24** |
| Genuine finger (first touch) | 4 / 5 (`80%`) | **10 / 10 (`100%`)** |
| Impostor finger accepts | 0 / 2 (`0%`) | **0 / 5 (`0%`)** |
| Matched SIFT pairs (genuine vs impostor) | — | **60–96** vs **3–4** (threshold: `10`) |
| Verification CPU time | — | **14–33 ms** |
| USB protocol errors | 0 | **0** |
| Persists across `fprintd` restart | Yes | **Yes** |

In day-to-day usage after switching to `4.1-2`, genuine touches consistently score well above threshold (`60–96` pairs vs `10`) and false rejects are rare.

### 2. Offline Stress-Test Comparison (Why PressMatch Was Chosen Over Alternatives)

To compare existing open-source `04f3:0c6e` matchers on equal footing, four pipelines were benchmarked offline (network-isolated, read-only) on **100 intentionally offset captures** from this exact `04f3:0c6e` sensor (**5 fingers × 20 deliberately shifted positions**).

> **Note:** This offline stress test intentionally used **only 12 enrolled images** and deliberately off-center captures to separate the matchers. The `23/100` false-reject figure reflects that constrained 12-image stress test — **not** real-world `4.1-2` performance with 24 enrolled images.

Protocol: 5-fold cross-validation holding out 4 touches per finger for testing and enrolling 12 touches from the remaining pool (each test touch evaluated once against its own finger and once against each of the other 4 fingers; thresholds left at each driver's defaults).

| Driver / Matcher | True Accepts (`/ 100`) | False Rejects (`/ 100`) | False Accepts (`/ 400`) | Notes |
|---|---:|---:|---:|---|
| **PressMatch 4.1** | **77** | **23** | **0** | **Best accuracy** (`79/100` with its own enroll filter) |
| [filip-rs/libfprint (`elanpress`)](https://github.com/filip-rs/libfprint/tree/157f5d68a5a9abe610a0841165fcd814ba4c3b3d/libfprint/drivers) | 48 | 52 | 0 | Solid backup; SIFT per-template without mosaic |
| [4mbrus/libfprint-elan-touch](https://github.com/4mbrus/libfprint-elan-touch) | 46 | 54 | 0 | Re-implemented matching pipeline in Python/OpenCV |
| [casimir-engineering/elan-fp-fix](https://github.com/casimir-engineering/elan-fp-fix) (NCC) | 91 | 9 | **90 (22.5%)** | **Not recommended for authentication** (`77–78/400` FAR even at 8 enroll images) |

Across 5 additional randomized shuffles (12 enroll images): PressMatch achieved **69–74 / 100** (mean `72.0`), `filip-rs` **38–47 / 100** (mean `42.8`), `4mbrus` **39–46 / 100** (mean `41.0`), all with **0 false accepts**.

> **Security finding:** The older NCC-based `elan-fp-fix` (`34fc394`) accepted **22.5% of impostor finger comparisons** on this dataset (and ~19.5% even with its default 8-image enrollment). We do not recommend using NCC-based drivers for system login or `sudo`.

### 3. Why `4.1-2` Increases Enrollment Count & Guards Partial Touches

Using the same 100-touch stress-test dataset with PressMatch's unchanged thresholds:

- **102 of 107 rejected genuine touches** (at 16 enroll images) had fewer than 6 matched pairs — below even the lowest threshold tier. The bottleneck was **fingertip coverage in the enrollment mosaic**, not overly strict thresholds:

| Enrolled Images | True Accepts (`/ 100`) | False Accepts (`/ 8000`) |
|---:|---:|---:|
| 8 | 58 | 0 |
| 12 | 68 | 0 |
| 14 | 74 | 0 |
| 16 *(upstream cap)* | 78 | 0 |
| 19 *(dataset max)* | **84** | **0** |

- **Synthetic edge-masking (simulating partial touches)** showed recognition dropping sharply once coverage fell below ~50% (`79%` full → `40%` at 50% area → `12%` at 30% → `0.5%` at 20%), while upstream's quality gate passed all masked frames straight to the matcher.
- **Two-touch probability** across 6 shuffles (at 12–16 enroll images): single touch `74%` (`444/596`), at least one match within two touches `92%` (`820/894`).

### Limitations & Caveats
- The offline dataset comes from a single user in a single session (multi-frame averaged captures); shuffled cross-validations reuse the same 100 images and are not independent populations.
- The live test sample (10 genuine + 5 impostor touches immediately after enrollment) is small and does not establish formal FAR/FRR certification across dry/wet skin, multiple users, or long-term drift.
- Because the compiled library is isolated from the distribution's `libfprint` package, **it does not automatically receive distro `libfprint` security updates**. Rebuild against newer `libfprint` releases or revert with `scripts/uninstall.sh` as needed.
- Tested specifically on **ELAN `04f3:0c6e` (`150 × 52`, fw `8.00`)**. Other `04f3:0c6e` firmware variants with different dimensions will be rejected safely by the `150 × 52` sanity check in `driver/elanpress.c`.

---

## Quick Start

### 1. Install Build Dependencies

**Fedora:**
```bash
sudo dnf install meson ninja-build gcc pkg-config git curl python3 \
  glib2-devel gusb-devel pixman-devel openssl-devel libgudev-devel \
  gobject-introspection-devel cairo-devel rpm-build
```

**Ubuntu / Debian:**
```bash
sudo apt install meson ninja-build gcc pkg-config curl python3 \
  libglib2.0-dev libgusb-dev libpixman-1-dev libssl-dev libgudev-1.0-dev \
  libgirepository1.0-dev libcairo2-dev
```

**Arch Linux:**
```bash
sudo pacman -S meson ninja gcc pkgconf curl python \
  glib2 libgusb pixman openssl libgudev gobject-introspection cairo
```

### 2. Build the Isolated Library

```bash
git clone https://github.com/mre31/elan-04f3-0c6e-libfprint.git
cd elan-04f3-0c6e-libfprint
./scripts/build.sh
```

`scripts/build.sh` automatically downloads `libfprint v1.94.100`, integrates `driver/elanpress*`, removes `0x0c6e` from the stock swipe driver `elan.h`, compiles `build/libfprint/libfprint-2.so.2`, and verifies `04f3:0c6e` is listed.

*(You can pass `--version <tag>` or `--tarball /path/to/libfprint.tar.gz` to target another `libfprint` version.)*

### 3. Install (Isolated to `fprintd` Only)

**Option A — Fedora RPM (recommended on Fedora):**
```bash
./scripts/build-rpm.sh
sudo dnf install ./dist/elan-0c6e-pressmatch-4.1-2.*.x86_64.rpm
```

**Option B — Any Linux distro with systemd:**
```bash
sudo ./scripts/install.sh
```

Both methods place `libfprint-2.so.2` in a private directory and add a systemd drop-in (`60-elan-0c6e-pressmatch.conf`) that sets `LD_LIBRARY_PATH` **only** for `fprintd.service`.

Verify that `fprintd` reports `press`:
```bash
busctl --system get-property net.reactivated.Fprint \
  /net/reactivated/Fprint/Device/0 net.reactivated.Fprint.Device scan-type
# Expected: s "press"
```

### 4. Enroll Your Finger (24 Touches)

Enroll via **GNOME Settings → System → Users → Fingerprint Login**, or from a terminal:
```bash
fprintd-enroll -f right-index-finger
```

**Tip for best accuracy:** Don't press the exact same spot 24 times. Do ~8 natural touches, then shift slightly up/down, left/right, and rotate slightly for the remaining touches — hold each press ~0.5 s without clicking the power button, then lift completely.

Test verification:
```bash
fprintd-verify
```

### 5. Uninstall / Roll Back to Stock `libfprint`

```bash
sudo ./scripts/uninstall.sh
```
*(Or on Fedora RPM installs: `sudo rpm -e elan-0c6e-pressmatch && sudo systemctl daemon-reload && sudo systemctl restart fprintd`.)*

Uninstalling cleanly restores your distribution's stock `libfprint` without touching PAM or deleting stored prints.

---

## Optional: GNOME Shell 51 Fingerprint Overlay

> **Not required.** The driver above works independently on GNOME, KDE, Sway/Hyprland, TTY `sudo`, and Polkit.

If you run **GNOME Shell 51** (e.g. Fedora 45) and want an OLED-friendly black fingerprint overlay that rises from the bottom edge of the screen directly above your laptop's physical sensor (on both the lock screen and desktop `sudo`/Polkit/enrollment prompts), see [`optional/gnome-extension/README.md`](optional/gnome-extension/README.md).

---

## Repository Structure

```text
├── driver/                    # PressMatch 4.1-2 ELAN 04f3:0c6e C/H sources
├── packaging/                 # Fedora RPM spec & fprintd systemd drop-in
├── scripts/
│   ├── build.sh               # Fetches libfprint, integrates driver, compiles
│   ├── build-rpm.sh           # Packages isolated Fedora x86_64 RPM
│   ├── install.sh             # Generic distro isolated systemd install
│   └── uninstall.sh           # Clean rollback to stock libfprint
├── optional/
│   └── gnome-extension/       # Optional GNOME 51 overlay & placement tool
└── COPYING                    # LGPL-2.1 license
```

---

## Credits & License

- Upstream press-mode mosaic SIFT matcher & ELAN driver: **[Alexander-Ettl/pressmatch-linux](https://github.com/Alexander-Ettl/pressmatch-linux)** (`v4.1`, commit `b97723a4`)
- Base library: **[libfprint](https://gitlab.freedesktop.org/libfprint/libfprint)** (`v1.94.100`)
- Prior ELAN press-mode work evaluated during benchmarking: [filip-rs/libfprint](https://github.com/filip-rs/libfprint), [4mbrus/libfprint-elan-touch](https://github.com/4mbrus/libfprint-elan-touch), [casimir-engineering/elan-fp-fix](https://github.com/casimir-engineering/elan-fp-fix)

Licensed under **LGPL-2.1-or-later** (see [`COPYING`](COPYING)), matching `libfprint` and upstream `pressmatch-linux`.
