# Manatee-One V1 Release (GTX Cards)

A package for playing an Xbox Series title on a **GeForce GTX 16-series** card (4 GB VRAM, no ray
tracing) on Windows 10 or 11. It runs the larp compatibility layer with the changes that make it smooth on
those cards: soft ray tracing, no-RT lighting, a memory budget that stops the stutter, and a driver-cache
trim that stops RAM creep.

> **This package does not contain larp, and it does not contain any game.** You download a larp base build
> yourself (Step 0 below), and you point the package at a copy of the game that you own.

---

## Contents

1. [What is in this release](#what-is-in-this-release)
2. [Requirements](#requirements)
3. [Step 0: download a larp base build](#step-0-download-a-larp-base-build)
4. [Install](#install)
5. [First launch](#first-launch)
6. [Options (options.ini)](#options-optionsini)
7. [In-game settings (F10)](#in-game-settings-f10)
8. [Native keyboard and mouse (truekeys)](#native-keyboard-and-mouse-truekeys)
9. [Launch settings reference](#launch-settings-reference)
10. [The recommended low-VRAM profile](#the-recommended-low-vram-profile)
11. [Troubleshooting](#troubleshooting)
12. [Repository layout](#repository-layout)
13. [Credits](#credits)
14. [License](#license)

---

## What is in this release

| Path | What it is |
|---|---|
| `package\bin\launch.ps1` | Starts the game with the 4 GB profile. Reads `options.ini` at every launch. |
| `package\bin\configure.ps1` | Asks for the game folder, the game's `.exe` file name and the output size, writes `options.ini`, and offers the optional libraries (Agility SDK, SDL3, DLSS, Streamline, FSR). |
| `package\bin\options.ps1`, `libraries.ps1` | The helpers the two scripts above read. |
| `package\configure.cmd`, `series-x.cmd`, `series-s.cmd` | Double-click entry points. |
| `package\options.ini` | Your launch options, documented line by line. |
| `package\bindings.ini` | Fallback keyboard and mouse bindings for the native input layer. |
| `patches\004-delusion-base-no-rt-lighting.patch` | Manatee-One changes for the DelusionFix base with gleb's soft ray tracing (see Step 0). |
| `patches\000` to `003` | The earlier Manatee-One patches for the larp recipe (see `patches\README.md`). |
| `launchers\larp-lighting.bat` | Builds patch 003 into a CNF / gamingwithhomie larp folder. |

### Feature summary

- **Soft ray tracing** (from gleb4456's LARP-no-rtx-fix). Ray-tracing shader paths stay as translated
  shaders, so the game does not fall back to a broken path on a card without DXR.
- **No-RT lighting** (Manatee-One patch 003 and 004). Cards without ray tracing build no BVHs, so a
  stand-in bounce light, ported from Darner, keeps interiors and shadows from going flat.
- **Memory budget.** A stream budget and low-VRAM mode keep the game inside the card's 4 GB. A stream budget
  below 2000 crashed in a dense area during testing, so the recommended floor is 2100.
- **Driver shader-cache trim.** NVIDIA's shader cache views are trimmed when free RAM falls below 5 GB,
  checked every 20 seconds. This stops RAM from filling up slowly during long sessions.
- **Pipeline warm-up** (`warm = used`). Compiles only the pipelines used before, so the first launch is
  faster. `warm = all` compiles everything at the menu.
- **Native keyboard and mouse** through truekeys (see below).

---

## Requirements

| | Minimum | Tested on |
|---|---|---|
| GPU | GeForce GTX 16-series, 4 GB VRAM (no ray tracing) | GTX 1650 SUPER, 4 GB |
| CPU | 4 cores / 8 threads | 4 cores / 8 threads |
| RAM | 16 GB | 16 GB |
| OS | Windows 10 or 11, 64-bit | Windows 11 Pro |
| Driver | NVIDIA Game Ready or Studio. Pick one and keep it. | |
| Tools for building | Git, Rust (the version pinned by the base build), Visual Studio Build Tools with "Desktop development with C++" | |
| Disk | About 10 GB free for the build, the caches and the first-launch pipelines | |
| Game | Your own copy, unpacked to a folder that holds its `.exe` | |

**Keep one driver.** Changing the driver invalidates the driver's shader cache, and the first world load
after that is slow.

---

## Step 0: download a larp base build

This package is the **launcher, settings and patches**. It needs a larp build to run. You download one of
these yourself, build it, and copy `larp.exe` into the package's `bin\` folder.

### Option A (recommended, the Retro-B / Retro-C recipe): DelusionFix 1.6.0 + gleb's soft ray tracing

1. Download **DelusionFix 1.6.0** from **https://github.com/DelusionalWizard/DelusionFix** (use the 1.6.0
   release, or a clone at that tag).
2. Get gleb4456's soft ray-tracing change from **https://github.com/gleb4456/LARP-no-rtx-fix**. It is a
   small change in `crates/larp-shader/src/emit/sites.rs` that keeps the BVH walks in the translated shaders.
   Its `PATCH-soft-rt` notes in that repository describe it.
3. Apply the Manatee-One patch from this repository, from the root of the DelusionFix tree:

   ```bat
   git apply path\to\manatee-one\patches\004-delusion-base-no-rt-lighting.patch
   ```

   The patch was made against gleb's 1.6.0 soft-RT tree. If `git apply` refuses, your tree differs from that
   tree: apply the hunks by hand. Each hunk is one idea.
4. Build:

   ```bat
   cargo build --release --locked -p larp
   ```

   Build output lands in `target\release\larp.exe`. Set `CARGO_TARGET_DIR` if you want it on another drive.
5. Copy `larp.exe` to the package's `bin\` folder.

### Option B: larp from the CNF / gamingwithhomie build (v1.1.12)

1. Download **larp** from **https://github.com/gamingwithhomie/larp**. The patch in this repository is written
   for **v1.1.12**.
2. Put that larp folder somewhere you can write to. Run `launchers\larp-lighting.bat` and give it the larp
   folder. It applies `patches\003-larp-no-rt-lighting.patch`, builds, and installs the result.
3. Copy the built `larp.exe` to the package's `bin\` folder.

### Option C: plain larp

**https://github.com/larpcity/larp** runs the same way, but the no-RT patches in this release are not written
for it. Use it only to test that the game starts. Option A or B is the one this release is tested on.

> The larp-based builds in options A, B and C are not included here. Each one is a separate upstream project
> with its own license. Please read its license before you redistribute a built `larp.exe`.

---

## Install

1. **Get this repository.** Download it, or clone it, to a folder with a short path such as
   `C:\Manatee\`. Keep the drive letter the same afterwards: the caches are keyed on it.
   Do not put the package inside the game's folder.

2. **Do Step 0**, and copy the built `larp.exe` into `package\bin\`.

3. **Run `package\configure.cmd`.** It asks for:
   - the **game folder** (the one with the game's `.exe`). Type or paste the full path, nothing else;
   - the **game's `.exe` file name**, for example `game.exe`, as it is in that folder;
   - the **output size**: `default`, or `1920x1080`, `1664x936`, `1280x720` for a cheaper render.

   It writes the answers into `options.ini`, then offers to download the Agility SDK, SDL3 and the optional
   upscaler libraries, each checked against a pinned SHA-256.

4. **Start the game.** Double-click `package\series-x.cmd`, or `series-s.cmd` for the Series S profile. The
   window stays open until the game exits, then shows the exit code.

5. **Read the log if something goes wrong.** `logs\play.log` is rewritten at every launch.

---

## First launch

The first launch is slow, and that is expected:

- The **first world load compiles pipelines**. Expect around 3 fps for 2 to 3 minutes after you enter the
  world. It settles once the caches are built. Do not quit during this.
- With `warm = used`, only the pipelines used before are compiled at the menu. The rest compile when first
  needed.
- Later launches are much faster.

If the picture is dark or untextured, or the world stays at a few frames per second after several launches,
see [Troubleshooting](#troubleshooting).

---

## Options (options.ini)

`options.ini` sits in the package's root folder. It is read at every launch. Each line is documented in the
file itself. Summary:

| Key | Values | Default | Notes |
|---|---|---|---|
| `game_dir` | full path to the game folder | (set by `configure.cmd`) | Without quotes, nothing after it on the line. |
| `game_exe` | the game's `.exe` file name, for example `game.exe` | (set by `configure.cmd`) | The file name only, no folder. |
| `frame_rate` | `30`, `40`, `60`, any number 1 to 1000, or `uncapped` | `60` | Wins over the frame-rate cap in the game menu. |
| `resolution` | `default`, `3840x2160`, `2560x1440`, `1920x1080`, `1664x936`, `1280x720` | `default` | Output size. A smaller size costs the card less. |
| `stream_budget` | `default`, or a number lower than the game's own, for example `2100` | `default` | Streamed texture and geometry budget in MB. **Do not go below 2000:** 1900 crashed in a dense area during testing. Use `2100`. |
| `licenses` | `none` | `none` | Add-ons are not supported in this package. Leave it at `none`. |
| `warm` | `all`, `used`, `off` | `all` | Pipeline pre-compilation at startup. The shipped sample uses `used`. |

Use `default` on any key to leave it to the game.

---

## In-game settings (F10)

Press **F10** in the game for the settings panel. Changes take effect while the game runs and are saved in the
`data\` folder inside the package.

- **Resolution.** If the panel says *environment*, the size is fixed by `options.ini`. Set `resolution` there to
  `default` to let the panel control it.
- **Upscaler.** FSR, performance mode, is the recommended choice on a GTX 16-series card. DLSS needs tensor cores
  and is not available on these cards.
- **Texture detail, LOD distance, MSAA, shadows, GI, VRS.** The low-VRAM profile is described below.
- **Controls.** The F10 controls page edits the keyboard and mouse bindings (see the next section).
- **VRAM row.** Shows current VRAM use. Keep it under about 3.9 GB for the smoothest play on a 4 GB card.

---

## Native keyboard and mouse (truekeys)

By default, the game's own input path is used. For a native keyboard and mouse setup, use **truekeys**:

**https://github.com/Night6767/native-truekeys**

truekeys reads the keyboard and mouse natively, so the game gets real key and mouse input instead of the
gamepad translation.

### Install truekeys

1. Download the installer from the truekeys repository and run it.
2. Point it at your game folder when asked.
3. Start the game. The mouse should now move the camera.

### Use it

- **Shift+F10** toggles between truekeys and the layer's own mouse camera. Use it if the mouse ever stops
  responding.
- The mouse is read with raw input (WM_INPUT). If the camera does not move right after you spawn, wait 2 to 3
  minutes in the world, click once in the game window, or press Shift+F10 to switch back and forth.
- Key and mouse bindings live in `truekeys.ini` in the game folder, or on the F10 controls page.
- truekeys supports specific game builds. If your game updates, check the truekeys repository for the supported
  build before expecting the mouse to work.

### Credits and license

truekeys is by FiveNine and the truekeys contributors. The repository is at
https://github.com/Night6767/native-truekeys, with the project page at https://fivenine.github.io/truekeys. The
repository is MIT-licensed. Its third-party content (Kenney input prompts, CC0) is listed in its
`THIRD-PARTY.md`.

---

## Launch settings reference

`launch.ps1` sets these for you. Any `LARP_*` variable you set in your own environment before running
`series-x.cmd` is kept.

| Variable | Value in the package | What it does |
|---|---|---|
| `LARP_SOFT_RT` | `1` | Keeps ray-tracing shader paths as translated shaders (soft RT). |
| `LARP_AMBIENT` | `0.8` | Bounce-light stand-in strength. Too dark: `1.0`. |
| `LARP_AMBIENT_AIR` | `1` | Light in the air. Hazy: lower it. |
| `LARP_AMBIENT_AIR_ROOM` | `1` | Lighting for dark interiors. |
| `LARP_WEATHER` | `classic` | Weather setting. |
| `LARP_LOW_VRAM` | `1` | Low-VRAM mode. |
| `LARP_KEPT_MIPS_MB` | `128` | Texture mips kept resident. |
| `LARP_PRELOAD_THREADS` | `8` | Preload threads. |
| `LARP_DRIVER_CACHE_PRESSURE_MB` | `5000` | Trim the NVIDIA shader cache when free RAM drops below this. |
| `LARP_DRIVER_CACHE_TRIM` | `20` | Seconds between cache checks. |
| `LARP_SHADER_REPLACE` | `bin\shader-replace-empty` | The shipped replacement shaders use ray queries, which these cards cannot run, so an empty set is used. |
| `LARP_PERF_OVERLAY` | `1` | Shows the frame and VRAM overlay. |

---

## The recommended low-VRAM profile

Tuned on a GTX 1650 SUPER (4 GB, 16 GB RAM) to keep VRAM under about 3.9 GB. Set it in the F10 panel:

- Texture detail two levels down, VRS on, FSR performance.
- Global illumination low. Most quality settings low or off.
- LOD scale 0.75. Texture LOD bias 0.5 for the global, material, building, object and HD groups.
- Vehicle HD count 2. Map MSAA off.

**Known issue.** Some floors and doors show a dotted pattern at distance. Turning TAA, LOD distance, texture
detail, VRS, ambient light and air light on or off did not remove it. It is still open.

---

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| Crash in a dense area (exit `0x80000003`) | Stream budget too low | Set `stream_budget = 2100` (or higher). Do not go below 2000. |
| Frames stuck at 1 to 3 fps after the first world load | Caches still building after a cache clear | Stay 2 to 3 minutes. If it persists over several launches, check `logs\play.log`. |
| Frame rate drops and RAM keeps climbing over a long session | NVIDIA shader cache growing | Keep `LARP_DRIVER_CACHE_PRESSURE_MB=5000` and `LARP_DRIVER_CACHE_TRIM=20`. Clear the NVIDIA shader cache once if it is already large. |
| Pipelines stuck around 5k in the log | Only used pipelines compile at the menu (`warm = used`) | Expected. Let the world load finish, or set `warm = all` once. |
| F10 says the resolution is *environment* | `options.ini` fixes the output size | Set `resolution = default` in `options.ini`. |
| Mouse does not move in the game | truekeys or the layer's mouse camera not active | See [Native keyboard and mouse](#native-keyboard-and-mouse-truekeys): wait 2 to 3 minutes, click once, or press Shift+F10. |
| `No larp.exe` at configure | Step 0 not done | Build a base (Step 0) and copy `larp.exe` into `package\bin\`. |
| `no game .exe in ...` at launch | `game_exe` missing | Run `configure.cmd` again and enter the `.exe` file name. |
| Textures missing or black after changing the driver | Driver shader cache invalid | Keep one driver. Expect a slow first launch after any driver change. |
| Launcher says runtime files are missing | Optional libraries not installed | Run `configure.cmd` again and accept the downloads. |

When you ask for help, send `logs\play.log`, your driver version, your larp base (Option A, B or C), and your
`options.ini` (without any personal path you do not want to share).

---

## Repository layout

```text
README.md                         this file (the release notes for the package)
NOTICE.md                         scope, provenance, licensing and redaction rules
LICENSE                           GPL-3.0 for code and patches
LICENSE-docs                      CC BY 4.0 for writing and art
patches\                          Manatee-One patches (000 to 004), GPL-3.0
launchers\                        the larp-lighting launcher and the 4 GB profile launchers
release-v1\                       this release: README and the package scripts
release-v1\package\               the package: launch and configure scripts, options, bindings
```

Nothing that belongs to a game is in this repository: no game files, no game binaries, no shader or pipeline
caches, no saves, no logs and no dumps.

---

## Credits

Every build and tool this release uses, and the work each one did:

- **larp** (larpcity/larp, https://github.com/larpcity/larp), the compatibility layer.
- **gamingwithhomie/larp** (https://github.com/gamingwithhomie/larp, homie fork), the base for patch 003 (v1.1.12).
- **DelusionFix 1.6.0** (DelusionalWizard, https://github.com/DelusionalWizard/DelusionFix), the base for the
  Option A build.
- **gleb4456/LARP-no-rtx-fix** (https://github.com/gleb4456/LARP-no-rtx-fix), soft ray tracing for cards without DXR.
- **Darner** (TrustNo1, tyr0nsur), the bounce-light stand-in ported for patches 003 and 004, and the mouse camera
  behaviour. GPL-3.0-or-later.
- **VIctory** (Marvisak), an earlier layer the Manatee-One recipe was measured against.
- **CNF** and **GimzzyLarp 3.0.0** (GIMZZY), the packages the Manatee-One patches fit.
- **sov87**, the weather fix.
- **larp-dilih** (RicerBoy), the driver shader-cache trim.
- **Shy** and **Des**, the research pack.
- **truekeys** (FiveNine; repository by Night6767), native keyboard and mouse.
- **AMD FidelityFX** (MIT), the upscaler libraries.
- **fxceless/victory-fork**, **Dathinel/victory-4gb** and **Mikulovefirefly/VIctory-GTX1080Ti**, the upstream work
  that the earlier Manatee-One patches build on.
- **Kenney** (CC0), the input prompt art used by truekeys.

If a credit is missing or wrong, open an issue.

---

## License

- Code and patches: **GNU GPL-3.0-or-later** (see `LICENSE`). The package scripts in `release-v1\package\` are
  modified versions of the larp package scripts and are released under the same license.
- Writing and art (this README, `NOTICE.md`, the logo): **CC BY 4.0** (see `LICENSE-docs`).
- Third-party components keep their own licenses, listed in their repositories.

Provided as is, without warranty, under GPL-3 sections 15 and 16.
