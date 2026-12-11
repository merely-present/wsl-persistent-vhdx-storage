# WSL Persistent VHDX Storage

A collection of PowerShell and Bash scripts with step-by-step guides for semi-automated setup of a dynamically expanding Btrfs VHDX, shared as a native Linux block device across WSL2 distributions and re-mounted automatically at Windows startup.

The repository contains two independent stages, combining scripts with manual setup and verification steps:

- `vhdx-setup`: step-by-step guide and scripts for creating, formatting and mounting the storage disk.
- `automount`: registration of a scheduled task to mount it at Windows startup without requiring an interactive Windows logon, plus an optional distro boot hook for recovery after `wsl --shutdown`.

## Properties

- Configurable maximum virtual disk size.
- Dynamic allocation from the host filesystem.
- Btrfs with `block-group-tree`.
- Zstandard level 3 compression.
- SSD allocation behavior and asynchronous discard.
- Shared mountpoint at `/mnt/wsl/<storage-name>`.
- Storage survives distro deletion and replacement.
- No stored credentials.
- No elevated interactive WSL sessions.
- No user-writable script executed by an elevated scheduled task.

## Requirements

- Windows 11 Pro with the Hyper-V PowerShell module available for `New-VHD`.
- WSL2.
- An account with administrator access for VHDX creation and scheduled-task registration.
- The scheduled tasks must run as the Windows account that owns the WSL distros.

## Validation

Tested environment:

- WSL 3.0.5.0.
- WSL kernel 6.18.58.1.
- Ubuntu 24.04 for initial setup.
- Upstream btrfs-progs 7.3.

Tested features: VHDX creation, formatting, mounting, verification, elevated mount-task registration, on-demand idempotence, explicit `wsl --shutdown` recovery through the distro boot hook, and automatic mounting at Windows startup before interactive sign-in.

## Usage order

1. Follow `vhdx-setup/README.md`.
2. Follow `automount/README.md`.
3. Add the distro boot hook only where automatic storage availability is required.

## Security model

The mount task runs a fixed inline PowerShell command with profiles disabled. It invokes `wsl.exe` by absolute path with fixed arguments and retries transient startup failures. It does not execute a user-editable script. Only users or processes permitted to modify the scheduled task can change its action; that permission is therefore security-sensitive. This is the same security boundary as invoking `wsl.exe` directly, because such permission already allows replacing the action with another executable.

The mount task uses `Highest` privileges because mounting a virtual disk currently requires elevation. Reassess this requirement when using newer Windows or WSL versions; see [Future checks](future-checks.md#elevated-vhdx-mounting).

The task uses S4U, so no account password is stored.
