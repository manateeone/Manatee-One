@echo off
rem ---------------------------------------------------------------------------
rem  MODIFIED 2026-11-29 by Manatee One contributors, from the champion
rem  launcher of fxceless/victory-fork (GPL-3.0 - see ../../LICENSE and
rem  ../../NOTICE.md). REDACTED COPY: it names no title, no title path and
rem  no title file. Set VICTORY_GAME_EXE to the executable file name.
rem ---------------------------------------------------------------------------
rem ---------------------------------------------------------------------------
rem  fxceless/victory-fork (now on VIctory-NVIDIA) on this PC:
rem  GTX 1650 SUPER 4 GB, 16 GB RAM, 4 cores, Windows 10.
rem
rem  Everything the layer prints goes to this window AND to fx-run-last.log
rem  (VICTORY_LOG_FILE), so you can watch shaders being built while it runs.
rem
rem  Agility SDK 1.619.6 must sit beside victory.exe:
rem    target\release\D3D12\D3D12Core.dll   - Windows 10's own runtime
rem    refuses the bindless root signature flags c00 this title uses.
rem
rem  First run: the shaders translate while the game runs. Later runs are
rem  the real measurement. The renderer and render scale need the patches
rem  in own_upscaler.rs - see VICTORY_UPSCALER/VICTORY_RENDER_SCALE below.
rem ---------------------------------------------------------------------------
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

rem --- a cache of its own: this build's translator differs from cgbj's -------
if not defined VICTORY_CACHE_DIR set "VICTORY_CACHE_DIR=%LOCALAPPDATA%\victory\cache-fxceless"
rem Every line to the window and to a file, so a run can be read back.
if not defined VICTORY_LOG_FILE set "VICTORY_LOG_FILE=%~dp0fx-run-last.log"
if not defined VICTORY_LOG set "VICTORY_LOG=info"

rem --- the fork's own tested profile scripts\play-foxhound.ps1 ---------------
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

rem --- the fork's own low-end settings ----------------------------------------
rem Submissions sent without a wait for each: the CPU runs ahead of the card.
set "VICTORY_LATE_WAIT=1"
rem No driver background shader threads on 4 cores.
set "VICTORY_D3D12_BACKGROUND=0"
rem The title's 30 s GPU watchdog: a pass over the screen waits at most this
rem long for its pipelines and is then dropped, so frames keep presenting.
set "VICTORY_SCREEN_WAIT_MS=2000"
rem 4 GB card: the build's own scaled budget for the card's buffer copies.
rem MEASURED (Manatee One, 2026-11-28): the 256 pin fought the build's own
rem scaling and cost ~200 ms/frame of CPU; 601 is this card's computed value
rem (913 -> 197 ms/frame, GPU 223 -> 97, preparing 307 -> 81).
set "VICTORY_CARD_BUFFERS_MB=601"
rem The low-end profile's texture budget - its VICTORY_TEXTURE_MAX has none here
rem here, this is the same 256 MB cap on the host copies the title fills.
set "VICTORY_TEXTURE_BUDGET_MB=256"
rem Levels on demand: a texture the title fills takes card memory only for
rem the levels it holds (2.2 to 3.0 GB of them on an 8 GB card are not held).
rem On 4 GB that is the difference between fitting and not.
set "VICTORY_LEVELS_ON_DEMAND=1"
rem The group-counter thread tickets are OFF: on 32-lane Turing cards (this
rem one) the ticket form of a console wave drawn as several host waves turns
rem skin and hair black (faces gone, eyes and teeth left). Another porter's
rem Turing finding, measured on the same part of the translator. It is part
rem of the shader cache key, so the shaders translate again on the first run
rem with it - watch the window while they do.
set "VICTORY_THREAD_TICKET=0"
rem Renderer port 1: the title's constants heap is used in place instead of
rem copied per frame (another porter's Turing measurement: 6 ms less of the
rem CPU's preparing a frame).
set "VICTORY_PORT_CONSTANTS=1"
rem The title's window is not larger than the desktop it runs on.
set "VICTORY_WINDOW_MAX=1920x1080"

rem --- the upscaler and render scale -----------------------------------------
rem Series S would use its FidelityFX path, whose shipping FSR4 only accepts
rem 1280x720 in and 1920x1080 out and cannot create its pipelines on a card
rem other than RDNA4. 6 asks for the title's own temporal upscaler instead,
rem which the title runs itself. 0.66 of 1920x1080 is 1267x713 to draw.
set "VICTORY_UPSCALER=6"
set "VICTORY_RENDER_SCALE=0.66"

rem --- the 43 RT-prep pipelines that cannot run on a 32-lane card -----------
rem Our own list, taken once: bvh_skinning and CS_Primary_GatherCopy feed a
rem ray-tracing builder that is off on 32-lane cards.
set "VICTORY_SKIP_PIPELINES="
if exist "%~dp0rt-work-off.txt" (
  for /f "usebackq delims=" %%h in ("%~dp0rt-work-off.txt") do set "VICTORY_SKIP_PIPELINES=%%h"
)

rem No frame cap while we measure: the fork's default is 1000 - uncapped.

"%runner%" run "%VICTORY_GAME_DIR%\%VICTORY_GAME_EXE%" --console series-s --execute
exit /b %errorlevel%