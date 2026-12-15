# Run in a separate pwsh process from Scoop so build settings stay local.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$AppDir,
    [Parameter(Mandatory)][string]$DataDir,
    [Parameter(Mandatory)][ValidatePattern('^\d+\.\d+\.\d+$')][string]$Release
)
$ErrorActionPreference = 'Stop'
$stock = Join-Path $AppDir 'eim-cli.exe'
$active = Join-Path $AppDir 'eim-active.exe'
$tools = Join-Path $DataDir 'tools'
$config = Join-Path $tools 'eim_idf.json'
if (!(Test-Path -LiteralPath $config)) { Write-Host 'No configured IDF yet. Using upstream EIM.'; return }
$settings = Get-Content -LiteralPath $config -Raw | ConvertFrom-Json
$selected = @($settings.idfInstalled | Where-Object id -eq $settings.idfSelectedId)
if ($selected.Count -ne 1 -or !(Test-Path -LiteralPath $selected[0].activationScript)) { throw 'No usable selected IDF' }
$id = $selected[0].id
$hash = (Get-FileHash -LiteralPath $stock).Hash
$cache = Join-Path $DataDir "psmodule-fix\$Release-$hash"
New-Item -ItemType Directory -Force -Path $cache | Out-Null
$env:EIM_DO_NOT_TRACK = 'true'
$env:PYTHONUTF8 = '1'
$probe = 'Write-Output ("EIM_NATIVE=" + (Get-Module Microsoft.PowerShell.Security).Path.StartsWith(($PSHOME + "\"), [StringComparison]::OrdinalIgnoreCase)); idf.py --version'
function Test-EimModule([string]$Exe, [string]$Label) {
    $log = Join-Path $cache "$Label.log"
    & $Exe --esp-idf-json-path $tools run --do-not-track true $probe $id *> $log
    $rc = $LASTEXITCODE
    $text = Get-Content -LiteralPath $log -Raw
    if ($rc -ne 0 -or $text -notmatch 'ESP-IDF v') {
        throw "IDF activation failed. Check $log"
    }
    if ($text -match 'Import-Module Microsoft\.PowerShell\.Security -Force') { return $false }
    if ($text -notmatch 'EIM_NATIVE=True' -or $text -match '(?im)^(Import-Module:|Warning:|警告[:：]|Error executing)') { throw "Unexpected diagnostics. Check $log" }
    return $true
}
if (Test-EimModule $stock 'upstream') {
    Write-Host 'Upstream EIM passed the native module check.'
    return
}
Write-Host "EIM $Release reproduced the PowerShell module conflict."
$candidate = Join-Path $AppDir 'eim-candidate.exe'
$cachedExe = Join-Path $cache 'eim-local.exe'
$record = Join-Path $cache 'verified.sha256'
if ((Test-Path $record) -and (Test-Path $cachedExe) -and
    (Get-Content $record -Raw).Trim() -eq (Get-FileHash $cachedExe).Hash) {
    Copy-Item $cachedExe $candidate -Force
} else {
    $build = Join-Path $env:LOCALAPPDATA 'eim-scoop-build'
    $src = Join-Path $build ("v$Release-" + [guid]::NewGuid().ToString('N').Substring(0,8))
    New-Item -ItemType Directory -Path $build -Force | Out-Null
    git clone --depth 1 --branch "v$Release" https://github.com/espressif/idf-im-ui.git $src
    if ($LASTEXITCODE) { throw 'Cannot fetch matching upstream tag' }
    Set-Location (Join-Path $src 'src-tauri')
    $file = (Resolve-Path 'src/lib/command_executor.rs').Path
    $code = [IO.File]::ReadAllText($file)
    $old = '$env:PSModulePath = [System.Environment]::GetEnvironmentVariable(''PSModulePath'', ''Machine'')'
    $new = '$env:PSModulePath = (Join-Path $PSHOME ''Modules'') + '';'' + [System.Environment]::GetEnvironmentVariable(''PSModulePath'', ''Machine'')'
    if ([regex]::Matches($code,[regex]::Escape($old)).Count -ne 1 -or
        $code -notmatch 'Import-Module Microsoft\.PowerShell\.Security -Force') { throw 'Upstream changed. Patch skipped.' }
    [IO.File]::WriteAllText($file,$code.Replace($old,$new))
    git diff --output="$cache\module.patch" -- src/lib/command_executor.rs
    $env:CARGO_TARGET_DIR = Join-Path $build 'target'
    $env:CARGO_PROFILE_RELEASE_OPT_LEVEL = '1'
    $env:CARGO_PROFILE_RELEASE_LTO = 'false'
    $env:CARGO_PROFILE_RELEASE_CODEGEN_UNITS = '16'
    $env:CARGO_NET_GIT_FETCH_WITH_CLI = 'true'
    cargo build --release --locked --no-default-features --features cli
    if ($LASTEXITCODE) { throw 'EIM CLI build failed' }
    Copy-Item "$env:CARGO_TARGET_DIR\release\eim.exe" $candidate -Force
}
if ((& $candidate --version | Out-String).Trim() -ne "eim $Release") { throw 'Candidate version mismatch' }
if (!(Test-EimModule $candidate 'candidate')) { throw 'Module conflict still present' }
Copy-Item $candidate $cachedExe -Force
(Get-FileHash $cachedExe).Hash | Set-Content $record
[IO.File]::Move($candidate, $active, $true)
Write-Host "Verified local EIM $Release activated. Signed upstream file kept as eim-cli.exe."