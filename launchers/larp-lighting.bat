<# : larp-lighting.bat - Manatee One patch 003 for larp v1.1.12 (GPL-3.0-or-later)
@echo off
setlocal
set "LL_SELF=%~f0"
set "LL_ARGS=%*"
powershell -NoProfile -ExecutionPolicy Bypass -Command "iex ([IO.File]::ReadAllText($env:LL_SELF))"
set "LL_EXIT=%errorlevel%"
echo.
pause
exit /b %LL_EXIT%
#>

# Light for cards without ray tracing, built into larp v1.1.12 from source.
#
#   larp-lighting.bat                       put it in your Larp folder and double-click
#   larp-lighting.bat "D:\Games\Larp"       or give the Larp folder (drag it onto the .bat)
#   larp-lighting.bat uninstall [folder]    puts the stock larp.exe and launch.ps1 back
#
# Needs: Git (git-scm.com), Rust (rustup.rs) and the Visual Studio Build Tools with
# "Desktop development with C++". The build takes 10-20 minutes and about 6 GB on the
# system drive (%LOCALAPPDATA%\larp-lighting). Nothing is downloaded but larp's source
# and, if it is not beside this file, the patch.

$ErrorActionPreference = 'Stop'
$Base = 'v1.1.12'
$BaseSha = '0890fd3009923a129944a3ae8eff21adc47c72c7'
$Upstream = 'https://github.com/gamingwithhomie/larp'
$PatchName = '003-larp-no-rt-lighting.patch'
$PatchUrl = "https://raw.githubusercontent.com/manateeone/Manatee-One/main/patches/$PatchName"
$Begin = '# >>> larp-lighting (Manatee One patch 003) >>>'
$End = '# <<< larp-lighting <<<'
$Block = @(
    $Begin,
    "`$env:LARP_AMBIENT = '0.8'          # bounce light; too dark -> 1.0",
    "`$env:LARP_AMBIENT_AIR = '1'        # light in the air; hazy -> lower",
    "`$env:LARP_AMBIENT_AIR_ROOM = '1'   # dark interiors",
    $End
)

function Stop-With($msg) { Write-Host "`nSTOP: $msg" -ForegroundColor Red; exit 1 }
function Step($msg) { Write-Host "`n== $msg" -ForegroundColor Cyan }

# The launcher's own text, with its encoding (UTF-8, with or without a byte-order mark).
function Read-Script($path) {
    $bytes = [IO.File]::ReadAllBytes($path)
    $bom = $bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF
    @{ Text = [IO.File]::ReadAllText($path); Encoding = New-Object Text.UTF8Encoding($bom) }
}
function Remove-Block($text) {
    $text -replace "(?ms)^[ \t]*$([regex]::Escape($Begin)).*?$([regex]::Escape($End))[ \t]*\r?\n", ''
}

# ---------------------------------------------------------------- arguments
$here = Split-Path -Parent $env:LL_SELF
$a = "$env:LL_ARGS".Trim()
$mode = 'install'
if ($a -match '^(?i)uninstall\b(.*)$') { $mode = 'uninstall'; $a = $Matches[1].Trim() }
$pkg = $a.Trim('"').Trim()
if (-not $pkg) {
    if (Test-Path (Join-Path $here 'bin\larp.exe')) { $pkg = $here }
    else { $pkg = (Read-Host 'Drag your Larp folder (the one with bin\larp.exe) here and press Enter').Trim().Trim('"') }
}
$bin = Join-Path $pkg 'bin'
$exe = Join-Path $bin 'larp.exe'
$stock = Join-Path $bin 'larp.stock.exe'
$launch = Join-Path $bin 'launch.ps1'
if (-not (Test-Path $exe) -or -not (Test-Path $launch)) { Stop-With "no bin\larp.exe and bin\launch.ps1 in $pkg" }
$build = Join-Path $pkg 'BUILD.txt'
if (-not (Test-Path $build) -or -not (Select-String -Path $build -Pattern '\bv1\.1\.12\b' -Quiet)) {
    Stop-With "this patch is for larp $Base only, and $build does not say $Base. Install larp $Base first ($Upstream/releases/tag/$Base)."
}
$running = Get-Process larp -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path -like "$bin\*" }
if ($running) { Stop-With 'the game is running from this folder: close it first' }

# ---------------------------------------------------------------- uninstall
if ($mode -eq 'uninstall') {
    Step "Putting stock larp back in $pkg"
    if (Test-Path $stock) { Move-Item -Force $stock $exe; Write-Host 'larp.exe: stock again' }
    else { Write-Host 'larp.exe: no larp.stock.exe here, left as it is' }
    $s = Read-Script $launch
    [IO.File]::WriteAllText($launch, (Remove-Block $s.Text), $s.Encoding)
    Write-Host 'launch.ps1: lighting switches removed'
    Write-Host "`nDone. The first start translates shaders again." -ForegroundColor Green
    exit 0
}

# ---------------------------------------------------------------- tools
Step 'Checking tools'
foreach ($tool in @(
        @{ Name = 'git'; Get = 'https://git-scm.com/download/win' },
        @{ Name = 'cargo'; Get = 'https://rustup.rs (then restart this window)' })) {
    if (-not (Get-Command $tool.Name -ErrorAction SilentlyContinue)) { Stop-With "$($tool.Name) not found. Get it from $($tool.Get)" }
}
Write-Host 'git and cargo found (the right Rust version installs itself on the first build)'

# ---------------------------------------------------------------- source
$work = Join-Path $env:LOCALAPPDATA 'larp-lighting'
$src = Join-Path $work 'src'
New-Item -ItemType Directory -Force $work | Out-Null
Step "larp $Base source in $src"
if (-not (Test-Path (Join-Path $src '.git'))) {
    git -c core.autocrlf=false clone --quiet --depth 1 --branch $Base $Upstream $src
    if ($LASTEXITCODE) { Stop-With 'could not download the larp source' }
} else {
    # Our own copy: clean it, so the patch goes onto the stock source again.
    git -C $src reset --quiet --hard; git -C $src clean -fdq
}
if ((git -C $src rev-parse HEAD) -ne $BaseSha) { Stop-With "$src is not larp $Base ($BaseSha); delete that folder and run again" }

# ---------------------------------------------------------------- patch
$patch = @($here, (Join-Path $here 'patches'), (Join-Path $here '..\patches')) |
    ForEach-Object { Join-Path $_ $PatchName } | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $patch) {
    $patch = Join-Path $work $PatchName
    Write-Host "patch not beside this file: downloading $PatchUrl"
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -UseBasicParsing -Uri $PatchUrl -OutFile $patch
}
Step "Applying $patch"
git -C $src apply --check $patch
if ($LASTEXITCODE) { Stop-With 'the patch does not fit this source' }
git -C $src apply $patch
if ($LASTEXITCODE) { Stop-With 'the patch did not apply' }

# ---------------------------------------------------------------- build
Step 'Building larp (10-20 minutes the first time)'
$env:CARGO_TARGET_DIR = Join-Path $work 'target'
Push-Location $src
try { cargo build --release --locked -p larp } finally { Pop-Location }
if ($LASTEXITCODE) { Stop-With 'the build failed (missing "Desktop development with C++" from the Visual Studio Build Tools is the usual cause)' }
$built = Join-Path $env:CARGO_TARGET_DIR 'release\larp.exe'

# ---------------------------------------------------------------- install
Step "Installing into $pkg"
if (-not (Test-Path $stock)) { Copy-Item $exe $stock; Write-Host 'stock larp.exe kept as bin\larp.stock.exe' }
Copy-Item -Force $built $exe
Write-Host 'bin\larp.exe: patched'

$s = Read-Script $launch
$text = Remove-Block $s.Text
$anchor = '(?m)^\$env:LARP_DATA_DIR\s*=.*\r?\n'
$m = [regex]::Match($text, $anchor)
if ($m.Success) {
    $nl = if ($m.Value.EndsWith("`r`n")) { "`r`n" } else { "`n" }
    $text = $text.Insert($m.Index + $m.Length, ($Block -join $nl) + $nl)
    [IO.File]::WriteAllText($launch, $text, $s.Encoding)
    Write-Host 'bin\launch.ps1: lighting switches added'
} else {
    Write-Host 'bin\launch.ps1: could not find where to add the switches. Add these lines after the LARP_DATA_DIR line yourself:' -ForegroundColor Yellow
    $Block | ForEach-Object { Write-Host "  $_" }
}

Write-Host @"

Done. Start the game as always (series-s.cmd or series-x.cmd).
- The first start translates shaders again: slow for a while, that is expected.
- The light only changes on cards without ray tracing (GTX 10/16 series and older).
- Too dark: raise LARP_AMBIENT in bin\launch.ps1 to 1.0. Hazy: lower LARP_AMBIENT_AIR.
- Undo: larp-lighting.bat uninstall
"@ -ForegroundColor Green
exit 0
