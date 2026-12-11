# VHDX Setup

Step-by-step guide and scripts for creating, formatting and mounting the shared storage disk. Run these steps once per newly created VHDX.

Replace `<storage-name>` with your own name and `<storage-directory>` with the absolute directory in which to store the VHDX. Use the same values throughout setup and automount registration. Names must start with a letter or digit and may contain only letters, digits, underscores and hyphens. The name determines the VHDX filename, Btrfs label and mountpoint.

From WSL, convert the Windows repository path and change to the project root with `cd "$(wslpath '<repository-path>')"`.

## 1. Create and bare-attach the disk

Run elevated PowerShell as the Windows account that owns the WSL distros:

```powershell
Set-Location <repository-path>
.\vhdx-setup\create-and-bare-attach-vhdx.ps1 -StorageName '<storage-name>' -StorageDirectory '<storage-directory>' -SizeBytes <size-bytes>
```

The script creates `<storage-name>.vhdx` in the absolute directory supplied through `-StorageDirectory`, creating the directory if necessary.

The script prints the exact byte count. Keep this value for the formatting safety check. The dynamic disk consumes host space only as data is written.

`New-VHD -SizeBytes` accepts a `UInt64` byte count. Per Microsoft's [numeric-literal documentation](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_numeric_literals#numeric-multipliers), PowerShell's `KB`, `MB`, `GB`, `TB` and `PB` suffixes are binary multipliers (`1024^1` through `1024^5`). Thus `TB` means TiB, despite its decimal-looking suffix; `TiB` is not a PowerShell numeric suffix. Plain decimal integers are also accepted.

`--bare` attaches the block device without trying to mount an unformatted filesystem.

## 2. Download upstream btrfs-progs

From a WSL distro:

```bash
cd <repository-path-in-wsl>
bash ./vhdx-setup/download-btrfs-progs.sh
```

Alternatively, from PowerShell in the project root:

```powershell
wsl bash ./vhdx-setup/download-btrfs-progs.sh
```

The script:

- Downloads upstream's official static btrfs-progs 7.3 release.
- Verifies its published SHA-256 checksum.
- Installs nothing into Ubuntu's package database.
- Creates the local `mkfs.btrfs` invocation name.

Expected version output:

```text
mkfs.btrfs, part of btrfs-progs v7.3
```

`-EXPERIMENTAL` means experimental support was excluded from the build.

## 3. Identify the correct block device

```bash
lsblk --output NAME,SIZE,FSTYPE,MOUNTPOINTS
```

For initial creation, identify the device that:

- Has exactly the byte count supplied to the creation script.
- Has no filesystem type (`FSTYPE` is empty).
- Has no mountpoint.

*Usually this is a device named like `sd*`, such as `sdd`.*

Confirm the full device name yourself. Device letters can change after attachment cycles.

## 4. Format the disk

Replace `<block-device>` with the confirmed device:

```bash
bash ./vhdx-setup/format-vhdx-btrfs.sh <block-device> '<storage-name>' <expected-size-bytes>
```

The script refuses to format unless the target:

- Is a block device.
- Is not mounted.
- Has exactly the supplied byte count.
- Has the verified 7.3 formatter available.

The resulting filesystem has:

- `block-group-tree`.
- `free-space-tree`.
- `no-holes`.
- `skinny-metadata`.
- `extref`.
- CRC32C checksums.
- Single-copy data.
- Duplicated metadata.
- Label `<storage-name>`.

Formatting creates a new filesystem UUID.

## 5. Detach and mount normally

In PowerShell:

```powershell
.\vhdx-setup\detach-vhdx.ps1 -StorageName '<storage-name>' -StorageDirectory '<storage-directory>'
.\vhdx-setup\mount-vhdx.ps1 -StorageName '<storage-name>' -StorageDirectory '<storage-directory>'
```

The active options are:

```text
ssd,compress=zstd:3
```

Btrfs enables asynchronous discard automatically because the virtual device advertises discard support.

## 6. Verify

In WSL:

```bash
bash ./vhdx-setup/verify-storage-mount.sh '<storage-name>'
```

Expected mountpoint:

```text
/mnt/wsl/<storage-name>
```

Optional feature verification:

```bash
sudo btrfs inspect-internal dump-super <block-device> |
    grep -Ei 'compat_ro_flags|incompat_flags|BLOCK_GROUP_TREE|FREE_SPACE_TREE|NO_HOLES'
```

`BLOCK_GROUP_TREE` should appear under `compat_ro_flags`.

## References

- [Microsoft: New-VHD](https://learn.microsoft.com/en-us/powershell/module/hyper-v/new-vhd)
- [Microsoft: PowerShell numeric literals](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_numeric_literals)
- [Microsoft: Mount a Linux disk in WSL2](https://learn.microsoft.com/en-us/windows/wsl/wsl2-mount-disk)
- [Upstream: btrfs-progs releases](https://github.com/kdave/btrfs-progs/releases/tag/v7.3)
- [Btrfs: mkfs.btrfs](https://btrfs.readthedocs.io/en/latest/mkfs.btrfs.html)
