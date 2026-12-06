<div align="center">

<img src="assets/manatee-logo.png" width="720" alt="Manatee One — a manatee in a helmet, sunset palette"/>

**Low-end · high seas — a measured playbook for playing an Xbox Series compatibility-layer port on a 4 GB NVIDIA card.**

</div>

---

## What this repository is

A complete, reproducible recipe for running an Xbox Series console compatibility layer on
low-end NVIDIA hardware, measured end-to-end on the hardest common class of that hardware:

| | |
|---|---|
| GPU | GTX 1650 SUPER, **4 GB VRAM**, 32-lane waves (Turing) |
| CPU | 4 cores / 8 threads |
| RAM | 16 GB |
| OS | Windows 10 or 11, any build |

Everything in this document is public and shareable: the **fork names**, the **switch names**,
the **measurements**, and the **reasoning**. It contains **no game files, no title name, no
title identifier, no paths to any title**, and nothing derived from a dump or a capture. See
[Contributing](#contributing-and-redaction-rules) — that rule is not negotiable.

The short version of the breakthrough: the same title went from *unplayable* (1.4 fps with a
broken picture, or a crash before the world) to **a stable picture at roughly 3–6 fps with
sessions that hold together for well past twenty minutes**, on the same card. None of it
required new hardware. It required understanding three separate walls — and one of the fixes
was a single number our own launcher had wrong.

---

## What is in the box

```text
patches/    000 + 001 + 002   the three patches, in apply order (GPL-3)
            003               CNF/larp builds only: light for cards without ray tracing (GPL-3)
launchers/  larp-lighting.bat builds + installs 003 into a larp folder (asks which larp source)
            champion.cmd      the launcher that carries the measured 4 GB profile
            overlay-mem.cmd   the same profile plus ONE experiment knob per run
            mem-queue.cmd     run a list of variants back to back
assets/     the logo (CC BY 4.0)
LICENSE     GNU GPL-3.0 — for the patches and launchers
LICENSE-docs  CC BY 4.0 — for the writing and the art
NOTICE.md   what is here, what is deliberately not, and who wrote what
```

Everything that cannot be shared is left out on purpose: no binaries, no SDK DLLs, no
shader caches, no logs, no dumps, and no game material of any kind — no title name, no
identifier, no file names, no paths (`NOTICE.md` has the full statement). You fetch the
Agility SDK and Rust yourself; the playbook says where.

---

## The result

Measured in the world, warm caches, same machine, one change at a time:

| Step | Change | Frame | Result |
|---|---|---|---|
| 0 | first working configuration | — | 1.4 fps, picture unstable |
| 1 | the title's own temporal upscaler (renderer 6) | — | 3.1 fps, picture stable |
| 2 | + render scale 0.66, levels on demand, RT-prep skip list, thread tickets off, constants heap in place | — | 3.8 fps |
| 3 | + the card-buffer limit restored to the build's own scaled default | **913 ms → 197 ms** | **steady 5+ fps, first stable build** |

The step-3 fix is the one nobody expects: the build **already computes** the right budget for
your card, and a hardcoded low-end override was fighting it. Details in
[Part 6](#part-6--the-memory-model-what-actually-crashes).

---

## Part 1 — the three walls

Before touching a single setting, know which wall each lever moves. Most wasted effort in
this scene comes from attacking the wrong one.

### Wall 1 — the hardware (cannot be upgraded by software)

| Wall | Why |
|---|---|
| No Wave64 | Console shaders are 64-wide waves; a 32-lane host card draws each console wave as two host waves. Every translation pays this tax. |
| No DLSS | DLSS needs tensor cores. GTX 16-series cards have none. Nothing brings DLSS to them. |
| No frame generation | Needs optical-flow hardware. Same story. |
| No FSR 4 | The Series S profile's shipping FSR 4 path only runs on RDNA4-class cards. On any other card it fails to build its pipeline states and then hands the title a null it dereferences. This is the first wall everyone hits: the exact log strings and the fix are in [When it goes wrong](#when-it-goes-wrong--the-symptom-table) |

An OS upgrade does not change any of these. Agility SDK and a new driver help with
everything else, but these four are silicon.

### Wall 2 — memory: three budgets, not one

Three different limits get confused with each other constantly, and telling them apart is
most of the work:

1. **The card's VRAM budget.** The OS hands the process a per-card byte budget. Allocations
   fail (out-of-memory errors from the driver) when the process exceeds it — this is what
   actually ends runs on a 4 GB card.
2. **The console-side arena.** The layer models the console's own memory budget for the
   title. When that arena is nearly full, the title starts failing its own allocations — and
   the failure is a null pointer in the title's code.
3. **The host's commit limit.** RAM plus the pagefile. Large, but not infinite.

Runs sometimes survive hours with the arena at 99 % and die in seconds with it at 70 % —
because what matters is the *card's* budget, not the arena. Measure before guessing.

### Wall 3 — the code: two patches decide whether anything runs at all

Both patches below are **mandatory**. Without the first, nothing starts. Without the second,
the title runs at less than half its eventual speed with a unstable picture.

---

## Part 2 — the two mandatory code patches

### Patch 1 — the Agility SDK exports

The title uses **bindless root signature flags** that the OS's built-in Direct3D 12 runtime
refuses on older Windows builds. The fix is two exported symbols in the layer's own binary,
which makes Windows load `D3D12Core.dll` from a `D3D12` folder next to the executable:

```rust
// apps/victory/src/agility.rs  (new file, ~40 lines)
#[no_mangle]
pub static D3D12_SDK_VERSION: u32 = /* the SDK version you ship */;
#[no_mangle]
pub static D3D12_SDK_PATH: *const u8 = b"D3D12\0".as_ptr();
```

wired in as:

```toml
# apps/victory/Cargo.toml
[features]
agility-sdk = []
```

```rust
// apps/victory/src/main.rs
#[cfg(all(windows, feature = "agility-sdk"))]
mod agility;
```

Symptoms when it is missing: the run refuses to start, or every dispatch drops, with no
obvious error message. On Windows 11 the OS runtime is usually new enough that this is
belt-and-braces; on Windows 10 it is the difference between running and not running.

### Patch 2 — the title's own temporal upscaler

The Series S profile asks for the shipped FidelityFX upscaler, which is RDNA4-only (Wall 1).
The patch makes the title select **its own internal temporal upscaler** and lets you set an
internal render scale, so the console quality path is bypassed:

* Renderer 6 (instead of the profile's FidelityFX path) — the picker returns the title's own
  temporal pass.
* Render scale, e.g. 0.66 of 1080p → 1280×720 drawn, 1920×1080 presented.

Each patch is written against the retail build's stock bytes, compared before writing, and
caches the patched copy under its own subfolder — so changing the scale swaps the image, it
cannot serve you a stale one.

Public forks that already carry one or both patches exist; see
[Part 8](#part-8--the-fork-landscape). If you start from a clone without them, the two-line
edits above are the whole change. **The exact, ready-to-apply patches are in
[`patches/000-agility-sdk-and-own-upscaler.patch`](patches/000-agility-sdk-and-own-upscaler.patch)
and [`patches/002-fidelityfx-upscaler-dir.patch`](patches/002-fidelityfx-upscaler-dir.patch)** —
apply them in order, then build:

```bat
git apply patches\000-agility-sdk-and-own-upscaler.patch
git apply patches\001-texture-drop-mips.patch
git apply patches\002-fidelityfx-upscaler-dir.patch
cargo build --release --locked -p victory --features agility-sdk
```

### When it goes wrong — the symptom table

Everything here was seen in a real log on this card class. Match your log against the
strings; the fix column tells you which patch, switch or step it is.

**Startup**

| What you see | What it is | The fix |
| --- | --- | --- |
| The run exits at once, or nothing happens and no error prints — sometimes a line about root-signature flags (a `c00` refusal) | The OS's built-in Direct3D 12 runtime refuses the title's bindless root signature | Patch 000 + `D3D12Core.dll` in `target\release\D3D12\` ([Part 4](#part-4--build-recipes)). Check the DLL first — it is the most common "nothing happens at all" |
| The pipeline library is rejected with `created for a different version` | You changed the driver or the build; the driver's own shader cache is invalid | Re-warm ([Part 5](#part-5--warm-the-cache)). The first run after any driver or build change is a warm, never a measurement |
| The log fills with translation lines for minutes; dispatches dropped `without a host pipeline` | Cold cache — the pipelines do not exist yet | Warm it. If it still drops when warm, `VICTORY_PIPELINE_WAIT_MS=10000` (queue item 3) |

**The FSR 4 startup crash (the one almost everybody hits first)**

| What you see | What it is | The fix |
| --- | --- | --- |
| `DeserializeComputePipelineStateX FAILED 0x80004001` with pass names like `FFX_FSR4_PASS_21..26`, `SPD`, `RCAS`; then a null read inside the title's own code (exit `0xC0000005`), or an invalid command → device removed `0x887A0006` → null deref in the vendor driver DLL | The Series S profile's shipped FSR 4 path, which only runs on RDNA4-class cards (Wall 1) | Patch 000: renderer 6 (the title's own temporal upscaler) + a render scale. If you wired in a substitute upscaler and see the same, its kernel list does not cover this title — measured, it declines at every size, and its fallback is this exact crash |

**Runtime**

| What you see | What it is | The fix |
| --- | --- | --- |
| Hundreds or thousands of `no upload buffer ... (0x8007000E) size=4194304` and the world renders **black and untextured** at interiors | The card is out of budget so the upload ring cannot allocate — textures never stream in | The memory wall, [Part 6](#part-6--the-memory-model-what-actually-crashes): release the render-target reserve (`VICTORY_CARD_ROOM_FOR_TARGETS_MB`), then patch 001 (mip drop), then the texture budget. `0x8007000E` always means the same wall |
| `host GPU failure: a host state prelude did not record (0x8007000E)` then exit `0x887A0005` | The same wall, one stage later | Same fix, and one change per run so you know which one moved |
| The title crashes deep into a run (minutes in) with a null read in the C runtime, and the crash context shows the title's arena ~98 % full | The *second* failure mode: the title's own allocations failing, not the card | [Part 6](#part-6--the-memory-model-what-actually-crashes) tells the two apart from the numbers printed every frame; the levers are the pagefile and the RAM-side budgets. Save the crash context on every crash |
| Two title processes on one card | Machine-wide instability, then nonsense everywhere | One title process at a time. Always |

**The picture, not the process**

| What you see | What it is | The fix |
| --- | --- | --- |
| Skin and hair black, faces gone (eyes and teeth left) | The group-counter thread-ticket form on a 32-lane card | `VICTORY_THREAD_TICKET=0` (in `launchers/champion.cmd`). It is part of the shader cache key, so the shaders translate again on the first run with it |
| Dark, empty-looking world after a render-scale change | Textures failing to upload (the `0x8007000E` row above) — not the scale | Fix the wall first; then check the scale (0.5 measured: no faster, and it does not shrink the interior texture demand) |

**Looks alarming, is harmless**

* `method not implemented object="command queue"` — a late vtable slot the layer stubs; runs fine.
* The census's ~74 missing imports (a video preroll codec, an HTTP client, the ray builder) — the title runs without them.
* `indirect records a frame ran empty for want of their list's budget (2^27), the largest cost of one 0` — zero-cost empties.
* A frame line reading 30 fps with 8 draws — that is a menu, not the world. Measure in the world.

### Patch 3 — the interior lever (optional but measured)

Not required to run, but the difference between an interior that loads and one that
doesn't on a full card: [`patches/001-texture-drop-mips.patch`](patches/001-texture-drop-mips.patch)
adds `VICTORY_TEXTURE_DROP_MIPS` / `VICTORY_TEXTURE_KEEP_SIDE`, ported from
`Dathinel/victory-4gb`. Off by default — unset, the code takes exactly the old path.
Full description in [`patches/README.md`](patches/README.md).

---

## Part 3 — the fresh-install checklist

In order. Skipping ahead costs you a run.

1. **Windows 11** (or 10) fully updated. Keep drive letters stable if you are copying a
   previous install: the caches key on the title's files.
2. **One driver, then never change it.** Any driver change invalidates the driver's own
   shader cache on disk, and you re-warm. Pick Game Ready or Studio and stay.
3. **Visual Studio Build Tools** with the *Desktop development with C++* workload (MSVC +
   Windows SDK). The layer is Rust but links the MSVC toolchain.
4. **Rust**, pinned to the version each fork pins in `rust-toolchain.toml`, plus the
   `x86_64-pc-windows-msvc` target.
5. **git**. (No LFS assets in this family of forks; the one binary asset, the BCPack tables,
   is fetched by a fork's own script or is in the fork.)
6. **The pagefile**, sized against your RAM — see [Part 6](#part-6--the-memory-model-what-actually-crashes).
   On 8 GB of RAM treat this as mandatory, not optional.
7. Clone the forks you want to evaluate (see [Part 8](#part-8--the-fork-landscape)). One
   folder per fork, never merged — the differences live in checksums and the environment.
8. Copy the title folder **as-is** (keep the drive letter; the caches key on it) and the
   data/save directories beside it. Saves go in the layer's data directory, never in the
   repository — both forks refuse to write caches or saves inside the repo.
9. Build ([Part 4](#part-4--build-recipes)), warm ([Part 5](#part-5--warm-the-cache)), then
   run ([Part 7](#part-7--running-and-reading-the-log)). In that order. A cold-build run is
   a wasted run.

Before your first run, run the layer's census if the fork has it: it lists which of the
title's imports the runtime covers and what the host reports (wave lanes, formats). One
command, and it settles whether the new box is what you think it is.

---

## Part 4 — build recipes

```powershell
# fxceless-lineage forks (the champion family)
# 1. the three patches from this repository, in order
git apply patches\000-agility-sdk-and-own-upscaler.patch
git apply patches\001-texture-drop-mips.patch
git apply patches\002-fidelityfx-upscaler-dir.patch
# 2. build
cargo build --release --locked -p victory --features agility-sdk
# 3. the Agility SDK beside the binary (fetch it from Microsoft - not in this repository)
mkdir target\release\D3D12
copy <Agility SDK>\D3D12Core.dll target\release\D3D12\
```

A missing `D3D12Core.dll` is a silent "refuses c00" startup failure — check for it before
blaming anything else. Some forks name their binaries differently (`m1lk.exe`, etc.); the
build artifacts are listed in each fork's README.

---

## Part 5 — warm the cache

**The step that decides whether a run is playable.** Translation is cached on disk, keyed on
the translator build *and* the translation-affecting switches. Everything else about a run
depends on this cache being warm.

```bat
rem translate every shader the archives contain (minutes, once per translator change)
set VICTORY_CACHE_DIR=<your cache folder>
victory.exe shaders "<title folder>\<the shaders archive>"
rem then make the pipelines earlier runs recorded, so the driver has them before a run needs one
victory.exe warm --used
```

Rules that will save you whole evenings:

* **The first run after any change of build, driver, or a translation switch is a warm, not
  a measurement.** Never take its fps number as a result.
* **Never skip pipelines while the cache is cold.** A skipped pipeline is never translated;
  skipping early poisons the cache.
* **Never point two forks at one cache directory.** The keys differ per fork and you cannot
  tell whose is whose.
* Signs the warm worked: the log stops printing translation lines, and the first frames of
  the next run present immediately instead of after several minutes of translating.

---

## Part 6 — the memory model, what actually crashes

The two failure modes look identical from the outside (a null read inside the title's own
code, a breakpad dump, the process exits with the access-violation code) and have completely
different causes. The evidence that tells them apart:

* **The card's VRAM budget vs actual use, printed in the log every frame.** If use exceeds
  the budget, every following allocation can fail — this is the one that ends runs.
* **The title's arena occupancy at the moment of death** (the crash context reports it). An
  arena at ~98 % full means the title is failing its own allocations.
* **System free memory and swap at death.** Wide free space rules the host out.

### The lever most people get wrong

The build computes a per-card budget for host copies of title buffers — it scales with the
card's own budget. A well-meant low-end profile then pinned that to a small constant. The
result: the card's share filled, and every large buffer copy fell back to the CPU, costing
**~200 ms of CPU per frame** that the card could have absorbed for free — a ~710 ms frame
dropped to ~197 ms by restoring the computed value.

**If your frame time is dominated by "preparing", check this number first.** The log prints
it at startup (card buffer limits) and the shape of the fallback in the frame line
("shader writes looked for on the CPU").

### The pagefile

Size it against the title's real needs, not the RAM: the plan is roughly *RAM + a large
fixed pagefile*, because the title's modeled footprint and the card's budget both land in
commit. On an 8 GB machine this is the difference between the arena failing and holding.
Make it fixed-size, then reboot.

### What the crash context is for

When a run dies, the dump's context records the title's arena occupancy, its streaming
queues, the frame number, the mission state, and the system's memory at the moment of death.
That is the primary evidence for the two failure modes above — save it on every crash.

---

## Part 7 — running and reading the log

Set the game directory, set the cache directory, run the layer's `run` with the console
profile you built for (usually the Series S profile for the smallest budget), and send the
output to a file you can read back.

The four lines that decide your next move, all printed per frame:

| Line | What it means | Which wall | Levers |
|---|---|---|---|
| GPU time | pixel and compute work on the card | Wall 1 | render scale; skipped heavy passes |
| "preparing" | CPU-side work per frame (refreshes, copies, snapshots, lists) | Wall 2/3 | the card-buffer budget; copy paths; the constants heap in place |
| copy-back | what comes back from the card after each submission | Wall 2 | late-wait levels; write-combined writes left on the card |
| dispatches dropped | passes whose pipeline does not exist yet | Wall 3 | warm the cache; pipeline wait length |

Then the frame line itself: fps, ms/frame, and the total draws. A frame with a low draw
count and 30 fps is usually a menu, not the world — measure in the world.

---

## Part 8 — the experiment queue, ranked

Each of these is one run, one change, with the reasoning attached. Results from this project
in brackets where measured.

1. **The card-buffer budget at the build's own computed value** — see Part 6. [913 ms → 197 ms
   on a 4 GB card, 4 cores, 16 GB]
2. **Render scale down to 0.66** (or the fork's equivalent) [1.4 → 3.1 fps with the upscaler
   patch]. **0.5 is measured and rejected** (2026-11-28, 4 GB card): no in-world fps gain —
   the frame was already CPU-bound in "preparing" — and the interior hit the same VRAM wall,
   2 GB over budget with 7 711 failed 4 MB upload allocations and a black, untextured
   picture. Lowering the pixel count does not lower texture demand.
3. **Pipeline wait length.** Longer waits trade responsiveness for completeness; the right
   value hangs off whether your cache is warm. Short waits (tens of ms) are the low-latency
   advice from the 4 GB community; long waits (seconds) belong to the warm case.
4. **Copy-back levers**: stage the copy-back later (late-wait levels), leave write-combined
   writes on the card. [copy-back ~110 ms → ~25 ms in the champion profile]
5. **The texture queue's room share and budget.** If the log shows uploads waiting for the
   card's budget, the room share is the lever — but raising it on a full card trades
   stability, not just memory.
6. **Wave-wide lowering.** On 32-lane cards, keep it on; forcing it off breaks volumetrics,
   faces and water. It is a known black-picture trap.
7. **The constants heap in place** (renderer port) — removes a per-frame copy of the title's
   constants heap.
8. **The RT-prep skip list**, one hash per pass that only feeds a ray-tracing builder that
   is off on this hardware class.

### Measured since this playbook was first written (2026-11-28/29)

One 4 GB card, 16 GB RAM, Windows 11, one change at a time:

| Change | Result |
| --- | --- |
| Card-buffer budget at the build's own computed value (601 MB, not the inherited 256 pin) | **913 → 197 ms/frame**, preparing 307 → 81, GPU 223 → 97; first build that survives past every earlier death window (25 min, no crash) |
| Render scale 0.5 | **Rejected** — see queue item 2 |
| Interior on the same card | textures are the wall: 5.2 GB in use of a 3.2 GB budget, upload ring dead, picture untextured. Levers that attack it: the render-target reserve (`CARD_ROOM_FOR_TARGETS_MB`), mip dropping (patch 001), the texture budget pin |

### What not to bother with on this class of hardware

* **DLSS, FSR 3, frame generation** — no tensor cores, no optical flow. Nothing to do.
* **The shipped FSR 4 path** — RDNA4-only; the failure mode is a crash.
* **Upscaler injection projects** aimed at the FSR 4/DLSS paths generally — measured here,
  the injection loaded and ran but declined the title's context at every size tried, and its
  fallback (the shipped upscaler) failed to build pipeline states. Wiring it in is easy;
  coverage of this title is the blocker.
* **Dynamic descriptor slot counts above the computed default** — on NVIDIA cards the heap
  is capped below the values these switches exist for; the branch that reads them never
  fires. The log confirms it.
* **Hard working-set caps** — they kill a title that models a large memory footprint.
* **Presets built for resizable-BAR machines with many cores** — what they do to the copy
  path costs whole frames on four cores without resizable BAR.

### The fork landscape

All public, all worth a clone — one folder each, never merged (see [Part 3](#part-3--the-fresh-install-checklist), step 7):

| Fork | What it is |
|---|---|
| `Dathinel/victory-4gb` | The closest spec match to this hardware class in the whole scene. Source of the mip-dropping texture levers (drop levels with a side-length floor) and the long pipeline wait. |
| `Mikulovefirefly/VIctory-GTX1080Ti` | Where the upscaler-directory integration comes from: one environment variable points the launcher at a different FidelityFX DLL folder. |
| `skornuta/HelixSR` (+ its memory-stack companion) | An upscaler-injection project aimed at replacing the FSR 4 path with its own kernel. Measured here: it loads and runs, but declines this title's context at every size tried, and its fallback crashes harder. Wiring it in is easy; coverage of this title is the blocker. |
| `trustno1-coder/VIctory-NVIDIA` | Reviewed for the NVIDIA-specific copy paths. Worth reading before touching the wait lists. |

---

## License

* **Code** (`patches/`, `launchers/`) — **GNU GPL-3.0**, as the works they modify
  (`LICENSE`, verbatim). These are modified versions of upstream works; the marking,
  the dates, the provenance and the corresponding-source pointer are in
  [`NOTICE.md`](NOTICE.md).
* **Writing and art** (`README.md`, this playbook, the logo) —
  **Creative Commons Attribution 4.0** (`LICENSE-docs`).

## Contributing and redaction rules

Issues and pull requests with **logs, frame lines, and switch sets** are the most useful
things you can bring. Rules:

* Never name the title, its files, its identifier, or any path to it, in any file, issue,
  PR, or capture. Say "an Xbox Series title", "the Series S profile", "the fork under test".
* Never commit captures, dumps, or save files, and no binaries — no SDK DLLs, no shader
  caches, no run logs. Everything we ship is text and source you can audit.
* Keep authorship of code you bring from elsewhere, and say where it came from.
* State what you measured, on what hardware, and what you did not test — including the runs
  that got worse. Negative results are as valuable as fixes here.