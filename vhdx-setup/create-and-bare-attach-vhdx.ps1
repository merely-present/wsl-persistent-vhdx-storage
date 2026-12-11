# Creates the dynamic storage VHDX and attaches it bare for formatting.
param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[A-Za-z0-9][A-Za-z0-9_-]*$')]
    [string]$StorageName,

    [Parameter(Mandatory = $true)]
    [ValidateScript({ [IO.Path]::IsPathRooted($_) })]
    [string]$StorageDirectory,

    [Parameter(Mandatory = $true)]
    [ValidateRange(1, [UInt64]::MaxValue)]
    [UInt64]$SizeBytes
)

$ErrorActionPreference = 'Stop'

trap {
    Write-Host ''
    Write-Error $_
    exit 1
}

$VirtualHardDiskPath = Join-Path $StorageDirectory "$StorageName.vhdx"
$VirtualHardDiskDirectory = Split-Path -Parent $VirtualHardDiskPath
$WslExecutablePath = "$env:ProgramFiles\WSL\wsl.exe"

if (Test-Path -LiteralPath $VirtualHardDiskPath) {
    throw "Refusing to overwrite the existing VHDX: $VirtualHardDiskPath"
}

if (-not (Test-Path -LiteralPath $WslExecutablePath)) {
    throw "WSL executable not found: $WslExecutablePath"
}

New-Item -ItemType Directory -Force -Path $VirtualHardDiskDirectory | Out-Null

Write-Host "Creating dynamic VHDX: $VirtualHardDiskPath"
Write-Host "SizeBytes: $SizeBytes"

New-VHD `
    -Path $VirtualHardDiskPath `
    -Dynamic `
    -SizeBytes $SizeBytes

& $WslExecutablePath --mount --vhd $VirtualHardDiskPath --bare

if ($LASTEXITCODE -ne 0) {
    throw "Bare attachment failed with exit code $LASTEXITCODE"
}

Get-Item -LiteralPath $VirtualHardDiskPath |
    Select-Object FullName, Length

Write-Host ''
Write-Host "Success: VHDX created and bare-attached as $StorageName."
