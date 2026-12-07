# Patches

Three patches, in apply order, against the public upstream tree
`fxceless/victory-fork` (GNU GPL-3.0). Modified by the Manatee One contributors,
2026-11-28/29, and released under GPL-3.0 as that license requires for modified
versions — see `../NOTICE.md` for the full marking and provenance.

```bat
rem from the root of an fxceless-lineage clone
git apply 000-agility-sdk-and-own-upscaler.patch
git apply 001-texture-drop-mips.patch
git apply 002-fidelityfx-upscaler-dir.patch
cargo build --release --locked -p victory --features agility-sdk
```

A patch that applies with an offset (`git apply -3`) is fine; a patch that refuses
(`patch does not apply`) means your tree has diverged — apply by hand, the hunks are
small and each patch is one idea.

---

## 000 — Agility SDK exports and the title's own temporal upscaler

**Without this, nothing runs, and with half of it nothing runs fast.** Two changes
that belong together:

1. **The Agility SDK exports.** The title uses bindless root-signature flags that the
   OS's built-in Direct3D 12 runtime refuses on older Windows builds. Two exported
   symbols in the layer's own binary make Windows load `D3D12Core.dll` from a `D3D12`
   folder beside the executable. Symptom when it is missing: the run refuses to start,
   or every dispatch drops, with no clear error. Fetch the Agility SDK from Microsoft
   and drop `D3D12Core.dll` into `target\release\D3D12\` — it is not in this repository.
2. **The title's own temporal upscaler.** The Series S profile asks for the shipped
   FidelityFX upscaler, which only runs on RDNA4-class cards. This part makes the title
   select its own internal temporal pass instead, and lets you set an internal render
   scale (`VICTORY_RENDER_SCALE`, e.g. 0.66 of 1080p). Each image is written against
   the retail build's stock bytes, compared before writing, and cached under its own
   subfolder, so changing the scale swaps the image — it cannot serve a stale one.

Driven by `VICTORY_UPSCALER=6` (renderer 6 = the title's own temporal) and
`VICTORY_RENDER_SCALE=0.66` in `launchers/champion.cmd`.

## 001 — `VICTORY_TEXTURE_DROP_MIPS` / `VICTORY_TEXTURE_KEEP_SIDE`

Ported from **Dathinel/victory-4gb** (after miaohaixiang1-netizen), the project
measured on the same card class that ships a fix for exactly the interior crash: on a
4 GB card the title's textures fill the budget and then no more are admitted, and
interiors push the card over it.

The host copy of every eligible 2D texture the title fills leaves out `N` (0–4) of the
title's largest levels; each level divides the bytes by about four.
`VICTORY_TEXTURE_KEEP_SIDE` keeps small textures whole (characters, props). Default
`0` — with the switch unset the code takes exactly the old path.

Guards: the host must not render to or write the texture, 2D, single-slice,
single-sample, at least 5 levels, shorter side ≥ 512 texels, and the sides the shift
halves into whole 4-texel blocks. The drop is folded into the existing `base`
computation, so host copy, views and uploads move together — the same machinery
`VICTORY_LEVELS_ON_DEMAND` already uses in production.

Known risk (from the source project, kept visible here): a title copy *between* two
textures where only one is dropped maps subresources differently. The first run's
picture decides.

The measured 4 GB values are `VICTORY_TEXTURE_DROP_MIPS=2` +
`VICTORY_TEXTURE_KEEP_SIDE=1024` — variant R in `launchers/overlay-mem.cmd`.

## 002 — `VICTORY_FIDELITYFX_DIR`

The pattern of **Mikulovefirefly/VIctory-GTX1080Ti**: every title `LoadLibrary` already
funnels through the launcher's own module loader. For the one file the FidelityFX
loader asks for, when `VICTORY_FIDELITYFX_DIR` names a folder holding a substitute
(either the `_dx12` or the `_xbox` name), the file is staged under the requested name
in the cache directory and mapped from there. No crate changes and the dispatch path
is untouched. Unset the variable and it is byte-identical to the stock path.

**Measured verdict, so you don't repeat the work:** the substitute tested here
(skornuta/HelixSR's HLX FSR 4, which runs FSR 4 as ordinary compute shaders on cards
without matrix hardware) loads and finds its companion DLL, but **declines this title's
upscale context at every size tried**, and its fallback — the shipped upscaler — fails
to build pipeline states on non-RDNA4 and can take the device down. The port is correct
and generic; coverage of this title is the blocker. The code stays for the day a
substitute covers it.
---

## 003 — larp: light for cards without ray tracing

`003-larp-no-rt-lighting.patch` is for **larp / CNF builds** (`gamingwithhomie/larp`). It is written
against `v1.1.12` and applies as is to `v1.1.8`–`v1.1.12`. `launchers/larp-lighting.bat` asks which larp
to build: Enter = the version your Larp folder runs (its `BUILD.txt`), or a larp tag / branch / commit,
or a larp source folder of your own (copied, never changed). On other versions it merges the patch in
(tested: v1.1.6, a 1.2.0 source, and the larp-based GimzzyLarp 3.0.0 source) and stops with the clashing file names if it does not fit.
It is not for the victory-lineage forks that 000–002 target.

On a card with no hardware ray tracing (GTX 10/16 series and older), the title's ray-traced
light finds nothing, and interiors render black. The patch makes two changes, and both apply
only on such a card:

1. **Ray queries.** Translated shaders answer ray queries as "nothing hit", instead of walking
   acceleration structures that nothing builds. Shader replacements that need ray tracing are
   skipped, so the device stops refusing those pipelines.
2. **Bounce-light stand-in.** `LARP_AMBIENT` turns on a stand-in for the missing bounce light.
   It is ported from Darner's `ambient.rs` (GPL-3.0-or-later), is off unless set, and never runs
   on a card that traces rays.

Start point on a GTX 1650 SUPER 4 GB: `LARP_AMBIENT=0.8`, `LARP_AMBIENT_AIR=1`,
`LARP_AMBIENT_AIR_ROOM=1`. If the picture is too dark, raise `LARP_AMBIENT` to 1.0. If it is
hazy, lower `LARP_AMBIENT_AIR`.

The shader translation cache key changes, so the first start after installing translates
shaders again.

**Easy way:** put `launchers/larp-lighting.bat` in your larp v1.1.12 folder and double-click it.
It downloads larp's source, applies this patch and builds it. It then puts the patched
`larp.exe` in your folder, keeping the stock one as `bin\larp.stock.exe`, and adds the three
switches to `bin\launch.ps1`.

To undo: `larp-lighting.bat uninstall`.

The script needs Git, Rust (rustup) and the Visual Studio Build Tools with "Desktop development
with C++".

**By hand:**

```bat
git -c core.autocrlf=false clone --depth 1 --branch v1.1.12 https://github.com/gamingwithhomie/larp
cd larp
git apply ..\patches\003-larp-no-rt-lighting.patch
cargo build --release --locked -p larp
```
