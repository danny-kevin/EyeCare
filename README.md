# EyeCare

A lightweight, native macOS menu bar eye-protection app written from scratch in Swift & SwiftUI.

## Features

- **Color Temperature (Blue-Light Filter):** Smoothly adjusts screen warmth from `1900K` to `6500K` using Tanner Helland blackbody approximation.
- **Software Brightness Dimming:** Dims display output (`25%`–`100%`) without altering hardware backlight PWM.
- **Dual Filter Modes:**
  - **Gamma LUT** (default): Directly updates display color lookup tables via CoreGraphics (`CGSetDisplayTransferByTable`) with minimal CPU/memory usage.
  - **Overlay**: Uses a click-through tint/dimming overlay window across all spaces/monitors — handy if HDR, Night Shift, or a virtual display overrides hardware gamma.
- **One-Click Presets:** Day (`5200K`), Reading (`4300K`), Night (`3200K`), Sleep (`2300K`), and Custom.
- **Auto Day / Night Schedule:** Automatically switches between Day and Night presets based on configurable hours.
- **20-20-20 Break Reminder:** Gentle floating countdown HUD every 20/30/45/60 minutes with Skip and Snooze controls.
- **Safe Restoration:** Automatically restores macOS ColorSync display settings whenever paused or quit.

## Build & Run

```bash
# Run unit tests
swift test

# Build release app bundle (dist/EyeCare.app)
./scripts/build_app.sh

# Launch the app
open dist/EyeCare.app
```

To install permanently, drag `dist/EyeCare.app` into `/Applications` (and optionally add it to **System Settings → General → Login Items** to start automatically on login).
