@echo off
rem ---------------------------------------------------------------------------
rem  MODIFIED 2026-11-29 by Manatee One contributors, from the champion
rem  launcher of fxceless/victory-fork (GPL-3.0 - see ../../LICENSE and
rem  ../../NOTICE.md). REDACTED COPY: it names no title, no title path and
rem  no title file. Set VICTORY_GAME_EXE to the executable file name.
rem ---------------------------------------------------------------------------
rem ---------------------------------------------------------------------------
rem  fxceless champion + the memory-layer A/B overlay (2026-11-28, new box).
rem
rem  Everything here is the champion profile (launchers/champion.cmd),
rem  UNCHANGED, plus exactly one measured A/B knob per run. The champion file
rem  is not edited until a knob proves itself; this file is the experiment.
rem
rem  Usage:   overlay-mem.cmd [variant]
rem
rem  Switch layer only, per the review of three public forks
rem  (the 8 GB prewarm-only fork, victory-memory-stack, VIctory-NVIDIA).
rem  Only switches THIS build actually reads are set: the champion's crates
rem  have no code for TEXTURE_MIP_DROP, COPY_PLAIN, QUEUE2, SLOT_EVICT,
rem  BUDGET_PACK, COMPARE_PIECES, PRELUDE_POOL, ALLOCATOR_TRIM, GPU_DETILE,
rem  PAGE_POOL/STAGING_PACK/TABLE_*/LIST_*/POOL_* (checked: 0 hits in
rem  crates/), so setting them here would be a no-op - they are the
rem  code-port depth, deliberately out of scope for this file.
rem  VICTORY_DYNAMIC_SLOTS is inert on NVIDIA: heaps cap at PORTABLE_VIEWS
rem  (1,000,000) and dynamic_slots() returns early before reading it
rem  (descriptor/host.rs:1973).
rem
rem  Variants (each one run, one knob, warm cache - no translate-affecting
rem  switch is touched, so no second warm is needed):
rem
rem  A  FILL_TITLE=1        the title's constants ring is written by the
rem                         title itself: a fill of 64 KiB or less does not
rem                         wait for every flight's copy-back. host.rs:2960
rem                         measures "some 30 ms of a 130 ms frame" of that
rem                         wait. Attacks our copy-back (100-118 ms) and the
rem                         "synchronous submission or present 53-66 ms"
rem                         settles. Risk: a constant a flight's shader
rem                         really writes can be read stale - watch the
rem                         picture for shimmering constants.
rem  B  WIDE_MERGE=1 RELAY=0
rem                         630 pieces and 40 MB a frame are merged back into
rem                         title memory on eight threads instead of one
rem                         (host.rs:2321). host.rs:2328: NOT with relay - the
rem                         champion runs RELAY=2, so this variant takes the
rem                         relay off to let the merge run. Either/or pair,
rem                         not an addition.
rem  C  TEXTURE_BUDGET_MB=512
rem                         THE TEXTURE WALL. resource.rs:1818: while this
rem                         env var is set it is a hard byte cap on host
rem                         texture copies and it BYPASSES
rem                         VICTORY_TEXTURE_ROOM_PERCENT entirely - so the
rem                         old C (room 94) would have done nothing. Run J
rem                         shows the queue pinned at our 256 MB pin:
rem                         "3515 uploaded so far (255 MB), 20190 waiting,
rem                         40091 passed over unmapped". Raising it lets the
rem                         queue drain. Careful: past the budget the system
rem                         moves card memory into the PC's memory, which
rem                         ended runs 20 and 24 - one step per run, watch
rem                         for black textures and the commit charge.
rem  D  LATE_WAIT_LISTS=1024
rem                         host lists in the air (host.rs:2767, default 256,
rem                         128 before). Against "113-129 ms of the card idle
rem                         behind the submitting thread".
rem  E  EARLY_TEXTURES_MS=40  textures brought in 40 ms early instead of 12
rem                         (draw.rs:170). Picture move; can cost fps.
rem  F  BAKE_TEXTURES_MS=10000 the title's character/decoration bake waits up
rem                         to 10 s for its textures instead of 1.5 s
rem                         (draw.rs:172): sharp, coloured characters; likely
rem                         costs fps; the picture worth of it.
rem  G  WAIT_RESIDENT=0     the 8 GB fork's direction: new card memory is not
rem                         waited for until mapped (host.rs:221, default
rem                         on). Shown for completeness - their box prefers
rem                         it; on 4 GB expect null views instead.
rem  H  LATE_WAIT=2         the handoff's own queue item (copy-back).
rem  I  CARD_WINDOWS_MB=512 the 8 GB fork's cap on card-memory windows. The
rem                         baseline logged 1316 windows in the PC's memory
rem                         alone at 5748 MB and the cap unset ("for want of
rem                         room under 0 MB"). Live knob in this build
rem                         (shadow.rs); attacks the memory surface the
rem                         crashcontext implicates.
rem  J  CARD_BUFFERS_MB=601 (the build's own default) - NOW THE BASELINE
rem                         Proven: 913 -> 197 ms/frame, GPU 223 -> 97,
rem                         preparing 307 -> 81, and the first stable build
rem                         (25 min, no crash). Folded into the profile above,
rem                         so this variant only re-states it. The detail:
rem                         our 4 GB profile pinned 256 MB while the build's
rem                         budget scaling gives a 3340 MB card 601 MB; at
rem                         256 the card's side filled and 209 MB/frame of
rem                         copies were searched on the CPU (the log said
rem                         "would have the card look there").
rem  K  CARD_ALL=1          the extreme of J: every copy takes the card's
rem                         memory (shadow.rs:405). Recommended only with
rem                         the other budget raised and watched; on 4 GB the
rem                         texture queue and the card compete.
rem  L  RENDER_SCALE=0.5    the handoff's §9.1: 960x540 of the 1080p output
rem                         instead of 1267x713. J's frame is GPU 97 ms with
rem                         pixel work in it - this is the biggest single
rem                         fps lever left. Costs sharpness; the title's own
rem                         temporal pass upscales it back.
rem  N  TEXTURE_BUDGET_MB unset + ROOM_PERCENT=94
rem                         the build's native gate instead of the hard pin:
rem                         room while the card's use (free block space and
rem                         the buffer/render-target reserves weighed) is
rem                         under 94 % of the budget (resource.rs:2126).
rem                         Adaptive, but it can run the card to its edge -
rem                         the 4 GB profile pinned the cap for a reason.
rem  O  CARD_ROOM_FOR_TARGETS_MB=1024
rem                         Dathinel/victory-4gb's lever: the tree keeps
rem                         3072 MB of the card for render targets by default
rem                         (resource.rs:1978, default 3072) even though they
rem                         hold ~1350 MB; the reserve comes back on a new
rem                         scene's 64 MB target growth and refuses the
rem                         texture queue. This is the interior-room
rem                         crash: the card went 4967 of 3143 MB at death.
rem                         1024 leaves room for textures. (The issue's
rem                         Marvisak/VIctory#3703 RFC is the long-term
rem                         architectural answer; this is the switch.)
rem  P  PIPELINE_WAIT_MS=10000
rem                         Dathinel's 4 GB launcher value: wait up to 10 s
rem                         for a pipeline instead of 2. Against the run's
rem                         107 dispatches dropped "without a host pipeline"
rem                         (12 being made) and M1LK's 237-260/frame. Fewer
rem                         dropped dispatches = fewer missing passes and a
rem                         lower crash probability.
rem  Q  SKIP_PIPELINES = Dathinel's 1034-hash list
rem                         (Dathinel's hash-list file). The
rem                         trustno1-coder RT-skip list: 1034 programs of the
rem                         ray-traced passes. Our own list has 43. Their
rem                         measurement: keeps the speed and gives the best
rem                         picture (character and room lit, white haze gone).
rem                         Changes the pipeline set, so it is a warm run.
rem  R  TEXTURE_DROP_MIPS=2 + TEXTURE_KEEP_SIDE=1024
rem  H  DEPRECATED - HELIXSR TRIED AND CLOSED (2026-11-28)
rem                         H = HLX FSR 4 (HelixSR, lonewolf0622) through
rem                         VICTORY_FIDELITYFX_DIR, renderer 7. Result: HLX
rem                         FSR 4 declines this title's upscale context at
rem                         every size tried (960x540 and the shipping
rem                         1280x720 -> 1920x1080): "HLX FSR 4 does not cover
rem                         this ... AMD's original instead". AMD's original
rem                         then fails DeserializeComputePipelineStateX
rem                         (hr=0x80004001, FFX_FSR4_PASS_21..26, SPD, RCAS)
rem                         and eventually records an invalid command: host
rem                         GPU device removed 0x887A0006, null deref in
rem                         nvwgf2umx.dll, title crash. The port (run.rs
rem                         ffx_upscaler_dir) stays - it works, the DLL just
rem                         does not cover this title. Do not re-run H.
rem                         THIS SESSION'S SECOND CODE PORT (run.rs): the
rem                         title's FidelityFX upscaler DLL can be replaced
rem                         from a folder of our own - set
rem                         VICTORY_FIDELITYFX_DIR to the folder holding
rem                         amd_fidelityfx_upscaler_dx12.dll (HelixSR's FSR 4
rem                         for cards without matrix hardware; the pattern of
rem                         Mikulovefirefly/VIctory-GTX1080Ti). Renderer 7
rem                         (FidelityFX) instead of 6 (the title's own
rem                         temporal), so the upscaling goes through HelixSR,
rem                         at half render scale - the upscaler is what makes
rem                         a low scale look right, and the pixel work is our
rem                         GPU wall. Unset the variable and renderer 6 and
rem                         the run is exactly as before.
rem                         copy of every eligible 2D texture the title fills
rem                         drops two of the title's largest levels (each level
rem                         divides the bytes by about four), keeping nothing
rem                         under 1024 texels on the longer side. Dathinel's
rem                         measured 4 GB value. Ported from
rem                         Dathinel/victory-4gb after miaohaixiang1-netizen.
rem                         Off by default: with the switch unset the code
rem                         takes exactly the old path. It is the house-crash
rem                         lever: the card went 1.6-1.8 GB over budget entering
rem                         interiors (shared and upload buffers refused with
rem                         0x8007000E, then host GPU failure). Watch the
rem                         picture for oversized fallbacks and the log for
rem                         translation volume; the first run also emits
rem                         translation lines from texture-driven changes.
rem
rem  Prints to the window AND to fx-mem-run-last.log (VICTORY_LOG_FILE).
rem  D3D12Core.dll beside victory.exe, Agility SDK 1.619.6, as the champion.
rem ---------------------------------------------------------------------------
setlocal EnableExtensions DisableDelayedExpansion
if not defined VICTORY_GAME_DIR (
  echo Set VICTORY_GAME_DIR to the folder containing your title executable. 1>&2
  exit /b 2
)
if not defined VICTORY_GAME_EXE (
  echo Set VICTORY_GAME_EXE to the title executable's file name. 1>&2
  exit /b 2
)
if not exist "%VICTORY_GAME_DIR%\%VICTORY_GAME_EXE%" (
  echo %VICTORY_GAME_EXE% not found in "%VICTORY_GAME_DIR%". 1>&2
  exit /b 2
)
set "runner=%~dp0target\release\victory.exe"
if not exist "%runner%" (
  echo No victory.exe: run cargo build --release --locked -p victory --features agility-sdk. 1>&2
  exit /b 2
)
if not exist "%~dp0target\release\D3D12\D3D12Core.dll" (
  echo No D3D12Core.dll beside victory.exe: copy it in - Agility SDK 1.619.6. 1>&2
  exit /b 2
)
if "%~1"=="" (set "MEMVARIANT=A") else (set "MEMVARIANT=%~1")

rem --- the champion's own cache: same build, no translate switch moves -------
if not defined VICTORY_CACHE_DIR set "VICTORY_CACHE_DIR=%LOCALAPPDATA%\victory\cache-fxceless"
if not defined VICTORY_LOG_FILE set "VICTORY_LOG_FILE=%~dp0fx-mem-run-last.log"
if not defined VICTORY_LOG set "VICTORY_LOG=info"

rem --- the champion profile, with J's fix folded in --------------------------
rem J (CARD_BUFFERS_MB=601, the build's own scaled default) is PROVEN: it
rem took the frame from 913/307-preparing/223-GPU to 197/81/97 and made the
rem build stable. Every later variant is measured against J, not against
rem the broken 256 pin. The champion launcher still holds 256 until its
rem result is folded in by hand.
rem --------------------------------------------------------------------------
set "VICTORY_THIN=1"
set "VICTORY_JOIN_PARTS=8"
set "VICTORY_RELAY=2"
set "VICTORY_RELAY_COPY=1"
set "VICTORY_WIDE_BACK=1"
set "VICTORY_CARD_REHASH_RUNS=1"
set "VICTORY_JOIN_COPIES=1"
set "VICTORY_CARD_STEPS=2"
set "VICTORY_CARD_AWAKE=1"
set "VICTORY_CARD_BUFFERS_MIN_KB=64"
set "VICTORY_INDIRECT_WINDOW=1"
set "VICTORY_INDIRECT_BATCH=2"
set "VICTORY_UPLOAD_AHEAD=1"
set "VICTORY_SHOW_AFTER=1"
set "VICTORY_MAP_THREADS=1"
set "VICTORY_WC_NO_BACK=1"
set "VICTORY_WC_NO_BACK_MIN_KB=1024"
set "VICTORY_SOFT_VIEWS=copies"
set "VICTORY_TEXTURE_POOL=1"
set "VICTORY_RIPE_BLOCKS=0"
set "VICTORY_TEXTURE_NO_WAIT=1"
set "VICTORY_TEXTURE_CATCHUP=0"
set "VICTORY_TEXTURE_STAGE_MS=16"
set "VICTORY_PRELUDE_UPLOADS=1"
set "VICTORY_SHOW_NEW_LATER=1"
set "VICTORY_POOL_SMALL=0"
set "VICTORY_TABLED_REREAD=1"
set "VICTORY_QUEUE_HOST_TEXTURES=0"
set "VICTORY_HEAP_SYNC_FIRST=1"
set "VICTORY_SYNC_IN_PLACE=1"
set "VICTORY_SPANS_QUICK=1"
set "VICTORY_SYNC_FINE=1"
set "VICTORY_HEAP_SYNC_AT_SUBMIT=1"
set "VICTORY_AMBIENT=0.8"
set "VICTORY_AMBIENT_AIR=1.5"
set "VICTORY_AMBIENT_SPECULAR=1"
set "VICTORY_EARLY_DEPTH=1"
set "VICTORY_LEAVE_OUT=02384a60fda6f2d0,731a39171b568298"
set "VICTORY_PIPELINE_BOOK=1"
set "VICTORY_LATE_WAIT=1"
set "VICTORY_D3D12_BACKGROUND=0"
set "VICTORY_SCREEN_WAIT_MS=2000"
set "VICTORY_CARD_BUFFERS_MB=601"
set "VICTORY_TEXTURE_BUDGET_MB=256"
set "VICTORY_LEVELS_ON_DEMAND=1"
set "VICTORY_THREAD_TICKET=0"
set "VICTORY_PORT_CONSTANTS=1"
set "VICTORY_WINDOW_MAX=1920x1080"
set "VICTORY_UPSCALER=6"
set "VICTORY_RENDER_SCALE=0.66"

rem --- the 43 RT-prep pipelines that cannot run on a 32-lane card ------------
set "VICTORY_SKIP_PIPELINES="
if exist "%~dp0rt-work-off.txt" (
  for /f "usebackq delims=" %%h in ("%~dp0rt-work-off.txt") do set "VICTORY_SKIP_PIPELINES=%%h"
)

rem --- the experiment: ONE knob, chosen by the variant ----------------------
if /i "%MEMVARIANT%"=="A" (
  set "VICTORY_FILL_TITLE=1"
  echo MEM-A: FILL_TITLE=1 - the title's constants ring does not wait for every flight's copy-back
)
if /i "%MEMVARIANT%"=="B" (
  set "VICTORY_RELAY=0"
  set "VICTORY_WIDE_MERGE=1"
  echo MEM-B: WIDE_MERGE=1 with RELAY=0 - copy-back merged on eight threads, not the relay
)
if /i "%MEMVARIANT%"=="C" (
  set "VICTORY_TEXTURE_BUDGET_MB=512"
  echo MEM-C: TEXTURE_BUDGET_MB=512 - texture queue's hard cap raised from 256
)
if /i "%MEMVARIANT%"=="L" (
  set "VICTORY_RENDER_SCALE=0.5"
  echo MEM-L: RENDER_SCALE=0.5 - 960x540 drawn, 1080p out
)
if /i "%MEMVARIANT%"=="N" (
  set "VICTORY_TEXTURE_BUDGET_MB="
  set "VICTORY_TEXTURE_ROOM_PERCENT=94"
  echo MEM-N: TEXTURE_BUDGET_MB unset + ROOM_PERCENT=94 - the build's native gate
)
if /i "%MEMVARIANT%"=="O" (
  set "VICTORY_CARD_ROOM_FOR_TARGETS_MB=1024"
  echo MEM-O: CARD_ROOM_FOR_TARGETS_MB=1024 - render-target reserve capped (the house-crash lever)
)
if /i "%MEMVARIANT%"=="P" (
  set "VICTORY_PIPELINE_WAIT_MS=10000"
  echo MEM-P: PIPELINE_WAIT_MS=10000 - wait up to 10 s for pipelines
)
if /i "%MEMVARIANT%"=="Q" (
  set "VICTORY_SKIP_PIPELINES="
  if exist "%~dp0rt_off_hashes_dathinel.txt" (
    for /f "usebackq delims=" %%h in ("%~dp0rt_off_hashes_dathinel.txt") do set "VICTORY_SKIP_PIPELINES=%%h"
  )
  echo MEM-Q: SKIP_PIPELINES = Dathinel's 1034-hash RT skip list
)
if /i "%MEMVARIANT%"=="R" (
  set "VICTORY_TEXTURE_DROP_MIPS=2"
  set "VICTORY_TEXTURE_KEEP_SIDE=1024"
  echo MEM-R: TEXTURE_DROP_MIPS=2 + TEXTURE_KEEP_SIDE=1024 - the ported house-crash lever
)
if /i "%MEMVARIANT%"=="D" (
  set "VICTORY_LATE_WAIT_LISTS=1024"
  echo MEM-D: LATE_WAIT_LISTS=1024 - host lists in the air, card fed while the CPU prepares
)
if /i "%MEMVARIANT%"=="E" (
  set "VICTORY_EARLY_TEXTURES_MS=40"
  echo MEM-E: EARLY_TEXTURES_MS=40 - textures 40 ms early instead of 12
)
if /i "%MEMVARIANT%"=="F" (
  set "VICTORY_BAKE_TEXTURES_MS=10000"
  echo MEM-F: BAKE_TEXTURES_MS=10000 - the bake waits up to 10 s for its textures
)
if /i "%MEMVARIANT%"=="G" (
  set "VICTORY_WAIT_RESIDENT=0"
  echo MEM-G: WAIT_RESIDENT=0 - new card memory not waited for until mapped
)
if /i "%MEMVARIANT%"=="H" (
  set "VICTORY_LATE_WAIT=2"
  echo MEM-H: LATE_WAIT=2 - submissions staged under the flights' shader writes
)
if /i "%MEMVARIANT%"=="I" (
  set "VICTORY_CARD_WINDOWS_MB=512"
  echo MEM-I: CARD_WINDOWS_MB=512 - card-memory windows capped at 512 MB
)
if /i "%MEMVARIANT%"=="J" (
  set "VICTORY_CARD_BUFFERS_MB=601"
  echo MEM-J: CARD_BUFFERS_MB=601 - the build's own scaled default for our card, back on
)
if /i "%MEMVARIANT%"=="K" (
  set "VICTORY_CARD_BUFFERS_MB=1024"
  set "VICTORY_CARD_ALL=1"
  echo MEM-K: CARD_BUFFERS_MB=1024 + CARD_ALL=1 - every copy takes the card's memory
)
echo %MEMVARIANT%| findstr /i "^[abcdefghijklnopqrh]$" >nul || (
  echo.
  echo   Unknown variant "%MEMVARIANT%". Variants: A B C D E F G H I J K L N O P Q R
  echo   Read the header for what each one attacks and its risk.
  echo.
  exit /b 2
)

rem No frame cap while we measure: the fork's default is 1000 - uncapped.

"%runner%" run "%VICTORY_GAME_DIR%\%VICTORY_GAME_EXE%" --console series-s --execute
exit /b %errorlevel%