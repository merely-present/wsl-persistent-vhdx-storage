#!/usr/bin/env bash
# Ensures the WSL-Mount-Storage scheduled task has mounted the shared Btrfs disk.
set -euo pipefail

Mountpoint="${1:-}"

if [[ -z "${Mountpoint}" ]]; then
    printf 'Usage: bash %s /mnt/wsl/<storage-name>\n' "$0" >&2
    exit 1
fi

if findmnt -rn -M "${Mountpoint}" -t btrfs >/dev/null; then
    exit 0
fi

/mnt/c/Windows/System32/schtasks.exe /run /tn "WSL-Mount-Storage" >/dev/null

for _ in {1..30}; do
    if findmnt -rn -M "${Mountpoint}" -t btrfs >/dev/null; then
        exit 0
    fi
    sleep 2
done

printf 'Storage is not mounted: %s\n' "${Mountpoint}" >&2
exit 1
