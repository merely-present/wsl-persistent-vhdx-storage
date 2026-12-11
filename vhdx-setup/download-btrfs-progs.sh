#!/usr/bin/env bash
# Downloads and verifies upstream btrfs-progs 7.3 without changing Ubuntu packages.
set -euo pipefail

trap 'printf "\nFailed to prepare btrfs-progs.\n" >&2' ERR

BtrfsProgsVersion='7.3'
BtrfsProgsDirectory="${HOME}/.local/opt/btrfs-progs-${BtrfsProgsVersion}"
BtrfsProgsReleaseUrl="https://github.com/kdave/btrfs-progs/releases/download/v${BtrfsProgsVersion}"

printf 'Downloading btrfs-progs %s to %s\n' \
    "${BtrfsProgsVersion}" "${BtrfsProgsDirectory}"

mkdir -p "${BtrfsProgsDirectory}"
cd "${BtrfsProgsDirectory}"

curl --fail --location --remote-name \
    "${BtrfsProgsReleaseUrl}/btrfs.box.static"
curl --fail --location --remote-name \
    "${BtrfsProgsReleaseUrl}/btrfs.box.static.sha256"

sha256sum --check btrfs.box.static.sha256
chmod u+x btrfs.box.static

# The all-in-one binary selects its operation from the invoked filename.
ln --symbolic --force btrfs.box.static mkfs.btrfs

./mkfs.btrfs --version

printf '\nSuccess: btrfs-progs %s downloaded and verified.\n' \
    "${BtrfsProgsVersion}"
