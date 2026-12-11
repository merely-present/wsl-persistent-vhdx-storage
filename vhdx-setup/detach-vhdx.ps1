# Unmounts and detaches the storage VHDX from WSL.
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
$WslExtendedPath = '\\?\' + $VirtualHardDiskPath

Write-Host "Detaching VHDX: $VirtualHardDiskPath"

& $WslExecutablePath --unmount $WslExtendedPath

if ($LASTEXITCODE -ne 0) {
    throw "Detach failed with exit code $LASTEXITCODE"
}

Write-Host ''
Write-Host "Success: VHDX detached: $VirtualHardDiskPath"
