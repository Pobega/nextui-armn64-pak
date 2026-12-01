# NextUI Nintendo 64 Pak (`ARMN64.pak`)

A Nintendo 64 emulator pak for [NextUI](https://github.com/LoveRetro/NextUI) powered by [armN64](https://github.com/MagnominusGit/armN64) (`aarch64` CPU & RSP recompilers with NEON) and MinArch hardware-accelerated rendering (`SET_HW_RENDER`).

Supports `tg5040` (TrimUI Smart Pro, TrimUI Brick, TrimUI Brick Pro), `tg5050` (TrimUI Smart Pro S), and `h700` (Anbernic RG35XX series) devices running NextUI.

---

## Features

- **AArch64 CPU & RSP Recompilers**: Pure C11 core built for Cortex-A53 (`ARMv8.0-A`) handhelds with NEON RSP vector acceleration.
- **GL & Exact CPU Renderers**: Uses armN64's fast GLES3 hardware renderer by default via MinArch `SET_HW_RENDER`, with live switching to armN64's multi-threaded software CPU renderer in the core menu.
- **Handheld-Friendly Controls Built In**: `R2 + Face Buttons` maps all four C-Buttons in place, and stickless handhelds (`default.cfg`, `default-brick.cfg`, `default-brickpro.cfg`) enable `Control Swap: D-Pad / Left Stick` with `Select + D-Pad` to toggle on the fly.
- **RetroAchievements & Save Compatibility**: Exposes byte-swapped N64 RDRAM (`RETRO_MEMORY_SYSTEM_RAM`) and uses `mupen64plus-next`-compatible `.srm` saves.
- **Built-In Extras**: Overscan cropping (`On` by default), 64DD support (`64DD_IPL.bin`), Controller Pak Manager, widescreen modes, and deterministic save states.

---

## Requirements

- **NextUI** (this PoC branch bundles a patched `minarch.elf` with OpenGL ES 3 hardware-rendering support (`SET_HW_RENDER`) and N64 RetroAchievements so it works on stock NextUI releases).
- Compatible handheld:
  - **tg5040**: TrimUI Smart Pro, TrimUI Brick, TrimUI Brick Pro (Allwinner A133p / PowerVR GE8300)
  - **tg5050**: TrimUI Smart Pro S (Allwinner A523 / Mali-G57 MC1)
  - **h700**: Anbernic RG35XX Plus, RG35XX H, RG35XX SP, RG40XX (Allwinner H700 / Mali-G31 MP2)

---

## Installation

### Manual Installation
1. Download `ARMN64.pak.zip` from releases or build it from source.
2. Extract the archive into your SD card under your platform's emulator directory:
   - For TrimUI Smart Pro / Brick / Brick Pro: `/mnt/SDCARD/Emus/tg5040/ARMN64.pak/`
   - For TrimUI Smart Pro S: `/mnt/SDCARD/Emus/tg5050/ARMN64.pak/`
   - For Anbernic RG35XX series: `/mnt/SDCARD/Emus/h700/ARMN64.pak/`
3. Alternatively, extract the unified multi-platform layout directly to `/mnt/SDCARD/Emus/$PLATFORM/ARMN64.pak/`.

---

## ROM Paths and Formats

Place Nintendo 64 ROM images in:
```
/mnt/SDCARD/Roms/Nintendo 64 (ARMN64)/
```

Supported formats:
- **`.z64`**, **`.n64`**, **`.v64`** (uncompressed ROMs)
- **`.ndd`** (64DD disk images; requires `64DD_IPL.bin` in `/mnt/SDCARD/Bios/ARMN64/`)
- **`.zip`**, **`.7z`** (compressed archives)

---

## Default Controls & Options

### Default Controls (N64 Port 1)
| NextUI Handheld | N64 Button |
| :--- | :--- |
| **D-Pad** | Control Stick on stickless handhelds (`D-Pad / Left Stick` swap), or D-Pad on dual-stick handhelds |
| **Left Analog Stick** | Control Stick (on stick-equipped devices) |
| **Right Analog Stick** | C-Buttons (on dual-stick devices) |
| **B** (South) | A Button (or **C-Down** while holding **R2**) |
| **Y** (West) | B Button (or **C-Left** while holding **R2**) |
| **A** (East) | **C-Down** (or **C-Right** while holding **R2**) |
| **X** (North) | **C-Left** (or **C-Up** while holding **R2**) |
| **L1** | L Trigger (or **Z Trigger** when `D-Pad / Left Stick` swap is active) |
| **R1** | R Trigger |
| **L2** | Z Trigger (or **L Trigger** when `D-Pad / Left Stick` swap is active) |
| **R2** | C-Buttons Mode (hold + face buttons for C-Up / C-Down / C-Left / C-Right) |
| **Start** | Start |
| **Select + D-Pad** | Toggle `D-Pad / Left Stick` Control Swap live |
| **Menu** | MinArch Quick Menu |

### Key Default Options
- `armn64_accuracy = hle`: Fast (HLE) mode by default; switch to `fle` (Fastest) for extra headroom or `mle`/`lle` for higher accuracy.
- `armn64_renderer = gl`: Fast GLES3 renderer by default; switch `armn64_gl_shaders` to `fast` if a game needs extra GPU headroom, or switch `armn64_renderer` to `cpu` for exact software RDP rendering.
- `armn64_resolution = 1`: Native resolution by default (raise to `2` / `2x` on `tg5050` or lighter games).
- `armn64_crop_overscan = enabled`: Crops TV overscan borders automatically.

---

## Building from Source

### Prerequisites
- `make`
- `podman` or `docker`
- `jq`, `zip`

The build system uses official LoveRetro cross-compiler toolchains:
- `ghcr.io/loveretro/tg5040-toolchain:latest`
- `ghcr.io/loveretro/tg5050-toolchain:latest`
- `ghcr.io/loveretro/h700-toolchain:latest`

### Build Targets
```bash
# Build tg5040, tg5050, and h700 cores and create dist/ARMN64.pak.zip
make release

# Build a single platform core
make build-tg5040
make build-tg5050
make build-h700

# Package release zip and standalone platform folders
make package

# Clean build artifacts
make clean
```

---

## License

This project packages [armN64](https://github.com/MagnominusGit/armN64), which is licensed under the GNU General Public License v2 (GPL-2.0). See [LICENSE](LICENSE) for full details.
