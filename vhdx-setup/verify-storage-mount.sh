#!/usr/bin/env bash
# Displays the active storage mount, filesystem type, options and capacity.
set -euo pipefail

trap 'printf "\nStorage verification failed.\n" >&2' ERR

StorageName="${1:-}"

if [[ -z "${StorageName}" ]]; then
    printf 'Usage: %s <storage-name>\n' "$0" >&2
    exit 1
fi

if [[ ! "${StorageName}" =~ ^[A-Za-z0-9][A-Za-z0-9_-]*$ ]]; then
    printf 'Invalid storage name: %s\n' "${StorageName}" >&2
    exit 1
fi

StorageMountPoint="/mnt/wsl/${StorageName}"

printf 'Verifying storage mount: %s\n' "${StorageMountPoint}"

findmnt --noheadings --output SOURCE,FSTYPE,OPTIONS \
    "${StorageMountPoint}"
df -hT "${StorageMountPoint}"

printf '\nSuccess: Storage is mounted at %s.\n' "${StorageMountPoint}"
