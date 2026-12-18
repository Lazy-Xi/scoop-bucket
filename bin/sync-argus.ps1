param(
    [Parameter(Mandatory)][string]$Exe,
    [Parameter(Mandatory)][ValidatePattern('^[a-fA-F0-9]{64}$')][string]$Hash,
    [switch]$Elevated
)

$ErrorActionPreference = 'Stop'
$programs = if ($env:ProgramW6432) { $env:ProgramW6432 } else { $env:ProgramFiles }
$service = Test-Path 'HKLM:\SYSTEM\CurrentControlSet\Services\ArgusPrivileged'
$admin = (Test-Path -LiteralPath "$programs\Argus Privileged\runtime\dev.argus.taskmanager") -or
         (Test-Path -LiteralPath "$programs\Argus Runtime\dev.argus.taskmanager")
if (!$service -and !$admin) { return }

$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
if (![Security.Principal.WindowsPrincipal]::new($identity).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    if ($Elevated) { throw "Administrator rights required." }
    $shell = if ($PSVersionTable.PSEdition -eq 'Core') { 'pwsh.exe' } else { 'powershell.exe' }
    $arguments = '-NoProfile -NonInteractive -File "{0}" -Exe "{1}" -Hash {2} -Elevated' -f $PSCommandPath, $Exe, $Hash
    $child = Start-Process "$PSHOME\$shell" -WindowStyle Hidden -Verb RunAs -ArgumentList $arguments -PassThru
    $child.WaitForExit()
    if ($child.ExitCode) { throw "Argus maintenance failed ($($child.ExitCode))." }
    return
}

# Follow packaging/windows/installer-hooks.nsh. Argus preserves the service
# owner and refreshes the Task Manager replacement only if already enabled.
$lock = [IO.File]::OpenRead($Exe)
try {
    if ((Get-FileHash -InputStream $lock -Algorithm SHA256).Hash -ne $Hash) {
        throw 'Argus.exe does not match the Scoop manifest.'
    }
    $steps = @('--argus-close-copies')
    if ($admin) { $steps += '--argus-admin-refresh' }
    if ($service) { $steps += '--argus-service-refresh' }
    foreach ($step in $steps) {
        $process = Start-Process -FilePath $Exe -ArgumentList $step -PassThru
        $process.WaitForExit()
        if ($process.ExitCode) { throw "$step failed ($($process.ExitCode))." }
    }
} finally {
    $lock.Dispose()
}
