# Future Checks

Review these assumptions when repeating this setup with newer Windows or WSL versions.

## Elevated VHDX mounting

The storage-mount task uses `Highest` privileges because mounting a virtual disk requires elevation in the current implementation.

Before using this setup again, check the current [WSL disk-mounting documentation](https://learn.microsoft.com/en-us/windows/wsl/wsl2-mount-disk) and [WSL release notes](https://github.com/microsoft/WSL/releases) to determine whether virtual-disk mounting still requires elevation. If a lower-privilege method becomes available, verify it before changing the scheduled task's run level.

## Upstream btrfs-progs download

The setup downloads upstream btrfs-progs 7.3 because the distro's older packaged version predated bug fixes for `block-group-tree` and its adoption as a formatting default. Although the older version supported the feature, it did not yet provide the maturity expected from the newer default.

Before using this setup again, check the distro's packaged `mkfs.btrfs` version and its [mkfs.btrfs documentation](https://btrfs.readthedocs.io/en/latest/mkfs.btrfs.html) to determine whether `block-group-tree` is enabled by default and includes the relevant fixes. If so, use the packaged version instead of downloading the upstream static binary. Confirm the resulting filesystem features after formatting.
