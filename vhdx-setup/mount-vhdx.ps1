# Mounts the formatted Btrfs VHDX with the selected storage options.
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

$VirtualHardDiskPath = Join-Path $StorageDirectory "$StorageName.vhdx"
$WslExecutablePath = "$env:ProgramFiles\WSL\wsl.exe"

$MountArguments = @(
    '--mount'
    '--vhd', $VirtualHardDiskPath
    '--type', 'btrfs'
    '--name', $StorageName
    '--options', 'ssd,compress=zstd:3'
)

Write-Host "Mounting VHDX: $VirtualHardDiskPath"
Write-Host "Mountpoint: /mnt/wsl/$StorageName"
Write-Host 'Options: ssd,compress=zstd:3'

& $WslExecutablePath @MountArguments

if ($LASTEXITCODE -ne 0) {
    throw "Mount failed with exit code $LASTEXITCODE"
}

Write-Host ''
Write-Host "Success: Storage mounted at /mnt/wsl/$StorageName"
