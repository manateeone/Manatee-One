@echo off
rem ---------------------------------------------------------------------------
rem  MODIFIED 2026-11-29 by Manatee One contributors, from the champion
rem  launcher of fxceless/victory-fork (GPL-3.0 - see ../../LICENSE and
rem  ../../NOTICE.md). REDACTED COPY: it names no title, no title path and
rem  no title file. Set VICTORY_GAME_EXE to the executable file name.
rem ---------------------------------------------------------------------------
rem ---------------------------------------------------------------------------
rem  Memory-layer A/B campaign on the champion.
rem
rem  Usage:   mem-queue.cmd BASE A C D B
rem
rem  Each variant is one full run. The launchers write their own logs; this
rem  script points each at its own file:
rem    BASE    -> the champion launcher, then fx-run-last.log is copied to
rem               fx-mem-BASE.log
rem    A-N     -> the overlay launcher, VICTORY_LOG_FILE=fx-mem-<V>.log
rem
rem  Between runs the title must be driven back into the world (the handoff's
rem  method: same save, same spot, minute 3 in the world). Each run ends the
rem  same way (crash or quit), then the next one starts itself.
rem
rem  Run from a normal window, not as administrator, with VICTORY_GAME_DIR set.
rem ---------------------------------------------------------------------------
setlocal EnableExtensions
if "%~1"=="" (
  echo Usage: mem-queue.cmd BASE A C D B 1>&2
  echo   BASE = champion baseline, A-R = overlay variants 1>&2
  exit /b 2
)
if not defined VICTORY_GAME_DIR (
  echo Set VICTORY_GAME_DIR first. 1>&2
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
:again
if "%~1"=="" goto done
set "V=%1"
shift
if /i "%V%"=="BASE" (
  echo.
  echo === champion baseline %date% %time% ===
  call "%~dp0champion.cmd"
  echo baseline exit=%errorlevel%
  if exist "%~dp0fx-run-last.log" copy /y "%~dp0fx-run-last.log" "%~dp0fx-mem-BASE.log" >nul
) else (
  echo %V%| findstr /i "^[abcdefghijklnopqr]$" >nul || (
    echo Unknown variant "%V%" - skipping. Variants: A B C D E F G H I J K L N O P Q R
    goto again
  )
  echo.
  echo === variant %V% %date% %time% ===
  set "VICTORY_LOG_FILE=%~dp0fx-mem-%V%.log"
  call "%~dp0overlay-mem.cmd" %V%
  echo variant %V% exit=%errorlevel%
)
goto again
:done
echo.
echo All variants finished. Logs: fx-mem-*.log in this folder.
exit /b 0