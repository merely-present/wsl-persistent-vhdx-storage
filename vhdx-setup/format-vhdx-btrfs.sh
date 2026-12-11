#!/usr/bin/env bash
# Formats one unmounted, exact-sized block device using upstream btrfs-progs 7.3.
set -euo pipefail

trap 'printf "\nFormatting failed.\n" >&2' ERR

TargetBlockDevice="${1:-}"
StorageName="${2:-}"
BtrfsFormatterPath="${HOME}/.local/opt/btrfs-progs-7.3/mkfs.btrfs"
ExpectedDeviceSizeBytes="${3:-}"

if [[ -z "${TargetBlockDevice}" || -z "${StorageName}" || -z "${ExpectedDeviceSizeBytes}" ]]; then
    printf 'Usage: %s <block-device> <storage-name> <expected-size-bytes>\n' "$0" >&2
    exit 1
fi

if [[ ! "${ExpectedDeviceSizeBytes}" =~ ^[1-9][0-9]*$ ]]; then
    printf 'Expected size must be a positive decimal byte count without leading zeros.\n' >&2
    exit 1
fi

if [[ ! "${StorageName}" =~ ^[A-Za-z0-9][A-Za-z0-9_-]*$ ]]; then
    printf 'Invalid storage name: %s\n' "${StorageName}" >&2
    exit 1
fi

if [[ ! -b "${TargetBlockDevice}" ]]; then
    printf 'Not a block device: %s\n' "${TargetBlockDevice}" >&2
    exit 1
fi

if findmnt "${TargetBlockDevice}" >/dev/null 2>&1; then
    printf 'Device is mounted. Detach it before formatting: %s\n' \
        "${TargetBlockDevice}" >&2
    exit 1
fi

if ! TargetDeviceSizeBytes="$(
    lsblk --bytes --nodeps --noheadings --output SIZE \
        "${TargetBlockDevice}" 2>/dev/null | tr --delete '[:space:]'
)" || [[ -z "${TargetDeviceSizeBytes}" ]]; then
    printf 'Could not determine device size; is it still attached? %s\n' \
        "${TargetBlockDevice}" >&2
    exit 1
fi

if [[ "${TargetDeviceSizeBytes}" != "${ExpectedDeviceSizeBytes}" ]]; then
    printf 'Refusing to format %s: expected %s bytes, found %s bytes\n' \
        "${TargetBlockDevice}" "${ExpectedDeviceSizeBytes}" "${TargetDeviceSizeBytes}" >&2
    exit 1
fi

if [[ ! -x "${BtrfsFormatterPath}" ]]; then
    printf 'Formatter missing. Run download-btrfs-progs.sh first.\n' >&2
    exit 1
fi

printf 'Formatting %s as Btrfs with label %s\n' \
    "${TargetBlockDevice}" "${StorageName}"
printf 'Feature: block-group-tree\n'

sudo modprobe btrfs

# This destroys the filesystem currently present on TargetBlockDevice.
sudo "${BtrfsFormatterPath}" \
    -f \
    -O block-group-tree \
    -L "${StorageName}" \
    "${TargetBlockDevice}"

printf '\nSuccess: Formatted %s with Btrfs label %s.\n' \
    "${TargetBlockDevice}" "${StorageName}"
