# Registers an elevated startup task for the shared storage VHDX without storing a password.
param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[A-Za-z0-9][A-Za-z0-9_-]*$')]
    [string]$StorageName,

    [Parameter(Mandatory = $true)]
    [ValidateScript({ [IO.Path]::IsPathRooted($_) })]
    [string]$StorageDirectory
)

$ErrorActionPreference = 'Stop'

trap {
    Write-Host ''
    Write-Error $_
    exit 1
}

$WslExecutablePath = "$env:ProgramFiles\WSL\wsl.exe"
$PowerShellExecutablePath = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
$ScheduledTaskUser = [Security.Principal.WindowsIdentity]::GetCurrent().Name
$StorageMountTaskName = 'WSL-Mount-Storage'
$VirtualHardDiskPath = Join-Path $StorageDirectory "$StorageName.vhdx"
$MountLogPath = Join-Path $StorageDirectory "wsl-mount-storage--$StorageName.log"
$EscapedVirtualHardDiskPath = $VirtualHardDiskPath -replace "'", "''"
$EscapedMountLogPath = $MountLogPath -replace "'", "''"

$MountRetryCommand = @"
`$ErrorActionPreference = 'Stop'
`$logPath = '$EscapedMountLogPath'
`$logWarningWritten = `$false
function Write-MountLog([string]`$Message) {
    try {
        `$entry = '[{0}] {1}' -f (Get-Date -Format 'yyyy-MM-ddTHH:mm:ss.fffK'), `$Message
        Add-Content -LiteralPath `$logPath -Value `$entry -Encoding UTF8
        `$lines = @(Get-Content -LiteralPath `$logPath)
        if (`$lines.Count -gt 128) {
            Set-Content -LiteralPath `$logPath -Value (`$lines | Select-Object -Last 128) -Encoding UTF8
        }
    } catch {
        if (-not `$logWarningWritten) {
            Write-Warning "Could not write or trim mount log '`$logPath': `$(`$_.Exception.Message)"
            `$logWarningWritten = `$true
        }
    }
}
Write-MountLog 'Starting storage mount task.'
`$exitCode = 1
for (`$attempt = 1; `$attempt -le 6; `$attempt++) {
    `$process = `$null
    `$standardOutput = ''
    `$standardError = ''
    try {
        `$startInfo = [Diagnostics.ProcessStartInfo]::new()
        `$startInfo.FileName = '$WslExecutablePath'
        `$startInfo.Arguments = '--mount --vhd "$EscapedVirtualHardDiskPath" --type btrfs --name "$StorageName" --options "ssd,compress=zstd:3"'
        `$startInfo.UseShellExecute = `$false
        `$startInfo.CreateNoWindow = `$true
        `$startInfo.RedirectStandardOutput = `$true
        `$startInfo.RedirectStandardError = `$true
        # WSL writes UTF-16LE when stdout/stderr are redirected.
        `$startInfo.StandardOutputEncoding = [Text.Encoding]::Unicode
        `$startInfo.StandardErrorEncoding = [Text.Encoding]::Unicode
        `$process = [Diagnostics.Process]::Start(`$startInfo)
        # Drain both pipes concurrently so neither buffer can fill and block wsl.exe.
        `$outputTask = `$process.StandardOutput.ReadToEndAsync()
        `$errorTask = `$process.StandardError.ReadToEndAsync()
        [Threading.Tasks.Task]::WaitAll(`$outputTask, `$errorTask)
        `$standardOutput = `$outputTask.Result
        `$standardError = `$errorTask.Result
        `$process.WaitForExit()
        `$exitCode = `$process.ExitCode
        `$diagnostic = ((@(`$standardOutput, `$standardError) -join ' ').Trim() -replace '\s+', ' ')
        if (`$exitCode -eq 0) {
            Write-MountLog "Mount attempt `$attempt succeeded with exit code 0. `$diagnostic"
            exit 0
        }
        # WSL prints this symbolic error to stdout but returns a generic failure code.
        # https://github.com/microsoft/WSL/blob/master/src/windows/service/inc/wslservice.idl
        # https://github.com/microsoft/WSL/blob/master/src/windows/wslc/core/Main.cpp
        if (`$standardOutput -match '(?m)^Error code: Wsl/Service/MountDisk/WSL_E_DISK_ALREADY_MOUNTED\s*`$') {
            Write-MountLog "Mount attempt `$attempt found storage already mounted; treating it as success. `$diagnostic"
            exit 0
        }
        Write-MountLog "Mount attempt `$attempt of 6 failed with exit code `$exitCode. `$diagnostic"
        Write-Warning "Mount attempt `$attempt of 6 failed with exit code `$exitCode."
    } catch {
        Write-MountLog "Mount attempt `$attempt of 6 failed: `$(`$_.Exception.Message)"
        Write-Warning "Mount attempt `$attempt of 6 failed: `$(`$_.Exception.Message)"
    } finally {
        if (`$null -ne `$process) { `$process.Dispose() }
    }
    if (`$attempt -lt 6) { Start-Sleep -Seconds 20 }
}
Write-MountLog 'Storage mount failed after 6 attempts.'
exit `$exitCode
"@
$EncodedMountCommand = [Convert]::ToBase64String(
    [Text.Encoding]::Unicode.GetBytes($MountRetryCommand)
)
$MountActionArguments = (
    '-NoProfile -NonInteractive -EncodedCommand {0}' -f $EncodedMountCommand
)

$StorageMountAction = New-ScheduledTaskAction `
    -Execute $PowerShellExecutablePath `
    -Argument $MountActionArguments

$StartupTrigger = New-ScheduledTaskTrigger -AtStartup

$StorageMountPrincipal = New-ScheduledTaskPrincipal `
    -UserId $ScheduledTaskUser `
    -LogonType S4U `
    -RunLevel Highest

$StorageMountSettings = New-ScheduledTaskSettingsSet `
    -StartWhenAvailable `
    -MultipleInstances IgnoreNew `
    -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries

Write-Host "Registering scheduled task: $StorageMountTaskName"
Write-Host "User: $ScheduledTaskUser"
Write-Host 'Logon type: S4U (no stored password)'
Write-Host 'Run level: Highest'
Write-Host 'Trigger: At system startup'
Write-Host 'Retry policy: 6 attempts, 20 seconds apart'
Write-Host "Log: $MountLogPath (newest 128 lines)"
Write-Host "Action: $PowerShellExecutablePath with a fixed inline retry command"

Register-ScheduledTask `
    -TaskName $StorageMountTaskName `
    -Description 'Attach and mount the shared WSL storage VHDX.' `
    -Action $StorageMountAction `
    -Trigger $StartupTrigger `
    -Principal $StorageMountPrincipal `
    -Settings $StorageMountSettings `
    -Force

Write-Host ''
Write-Host "Success: Registered scheduled task $StorageMountTaskName."
