<# : larp-lighting.bat - Manatee One patch 003 for larp / CNF builds (GPL-3.0-or-later)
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

# Light for cards without ray tracing, built into larp from source. It asks which larp to
# build: Enter = the version your Larp folder runs (BUILD.txt), or any larp tag, branch or
# commit, or a larp source folder of your own. Written against v1.1.12; on another larp it
# is merged in, and it stops and says so if it clashes.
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

# Which larp to build: by default the one this folder runs (its BUILD.txt), so the
# patched exe is the same larp plus the light. Or any tag, branch or commit of larp,
# or a larp source folder of your own (it is copied; your folder is not changed).
$buildTxt = Join-Path $pkg 'BUILD.txt'
$have = if (Test-Path $buildTxt) { Get-Content $buildTxt -TotalCount 1 } else { '' }
$version = if ($have -match '\b(v\d+\.\d+\.\d+(?:-[\w.]+)?)') { $Matches[1] } else { '' }
$commit = if ($have -match ' - \S+ ([0-9a-f]{7,40}) - ') { $Matches[1] } else { '' }
$default = if ($version) { $version } else { $Base }
Step 'Which larp source to build'
if ($have) { Write-Host "This folder runs: $have" }
$answer = $env:LARP_LIGHTING_SRC
if (-not $answer) {
    Write-Host "Press Enter for larp $default, or type a larp tag / branch / commit (from $Upstream),"
    Write-Host 'or drag a larp source folder (the one with Cargo.toml) here.'
    $answer = Read-Host 'Source'
}
$answer = "$answer".Trim().Trim('"').Trim()
if (-not $answer) { $answer = $default }

# rd, not Remove-Item: git keeps read-only files that Remove-Item leaves behind.
if (Test-Path $src) { cmd /c rd /s /q "`"$src`"" }
if (Test-Path $src) { Stop-With "could not empty $src (is a window or editor open in it?)" }
if (Test-Path (Join-Path $answer 'Cargo.toml')) {
    if (-not (Test-Path (Join-Path $answer 'apps\larp'))) { Stop-With "$answer is not a larp source folder (no apps\larp)" }
    Write-Host "copying $answer (leaving out target\ and .git\)"
    robocopy $answer $src /E /XD target .git /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { Stop-With "could not copy $answer" }
    git -C $src init --quiet
    git -C $src -c core.autocrlf=false add -A
    git -C $src -c user.name=larp-lighting -c user.email=larp-lighting@localhost commit --quiet -m source
    $what = "your source $answer"
} else {
    git init --quiet $src
    git -C $src remote add origin $Upstream
    $ErrorActionPreference = 'Continue'
    git -C $src -c core.autocrlf=false fetch --quiet --depth 1 origin $answer 2>$null
    $ErrorActionPreference = 'Stop'
    if ($LASTEXITCODE) { Stop-With "larp has no tag, branch or full commit '$answer' ($Upstream). A short commit only works as part of a tag; type the tag (like $default)." }
    git -C $src -c core.autocrlf=false checkout --quiet FETCH_HEAD
    if ($LASTEXITCODE) { Stop-With "could not check out larp $answer" }
    $what = "larp $answer ($((git -C $src rev-parse HEAD).Substring(0, 7)))"
    if ($answer -eq $version -and $commit -and -not (git -C $src rev-parse HEAD).StartsWith($commit)) {
        Write-Host "note: $version is commit $((git -C $src rev-parse HEAD).Substring(0, 7)), your BUILD.txt says $commit" -ForegroundColor Yellow
    }
}
Write-Host "source: $what"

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
# git's messages on stderr must not stop the script (Windows PowerShell 5.1).
$ErrorActionPreference = 'Continue'
git -C $src apply --check $patch 2>$null
if ($LASTEXITCODE -eq 0) {
    git -C $src apply $patch
} else {
    # Written against larp $Base: on another larp, merge it with the files of $Base
    # as the common base, so changes that do not touch the same lines still go in.
    Write-Host "the patch was written for larp $Base; merging it into $what"
    git -C $src -c core.autocrlf=false fetch --quiet --depth 1 $Upstream "refs/tags/${Base}:refs/tags/$Base"
    git -C $src apply --3way $patch
    if ($LASTEXITCODE) {
        # Hunk by hunk instead: a part that only touches test code (mod tests) is not
        # in larp.exe, so a larp without that test can go without it. Anything else
        # that does not fit stops here.
        git -C $src reset --quiet --hard; git -C $src clean -fdq
        git -C $src apply --reject $patch 2>$null
        $rej = @(Get-ChildItem -Path $src -Recurse -Filter *.rej)
        $bad = @($rej | Where-Object { Select-String -Path $_.FullName -Pattern '^@@ .* @@(?! mod tests)' -Quiet })
        if ($rej.Count -eq 0 -or $bad.Count) {
            $files = if ($bad.Count) { $bad | ForEach-Object { $_.FullName.Substring($src.Length + 1) -replace '\.rej$', '' } } else { @('(see the messages above)') }
            Stop-With ("the patch does not fit $what. Files where it clashes:`n  " + ($files -join "`n  ") +
                "`nPick a larp nearer $Base, or ask for an updated patch.")
        }
        $rej | ForEach-Object { Write-Host "left out (test code only): $($_.Name -replace '\.rej$', '')"; Remove-Item $_.FullName }
        $global:LASTEXITCODE = 0
    }
}
if ($LASTEXITCODE) { Stop-With 'the patch did not apply' }
$ErrorActionPreference = 'Stop'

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
Write-Host "bin\larp.exe: patched ($what)"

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
