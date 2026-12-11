# Automatic Mounting

Replace `<storage-name>` and `<storage-directory>` with the same storage name and absolute storage directory used during VHDX setup.

Uses the `WSL-Mount-Storage` scheduled task to mount the shared disk with `Highest` privileges.

The task runs as the Windows account that owns the WSL distros. It uses S4U and stores no password.

The mount task also runs on demand from ordinary WSL shells through Task Scheduler. It does not elevate the calling WSL shell.

## 1. Register the mount task

Run elevated PowerShell as the Windows account that owns the WSL distros:

```powershell
Set-Location <repository-path>
.\automount\register-storage-mount-task.ps1 -StorageName '<storage-name>' -StorageDirectory '<storage-directory>'
```

The task:

- Runs at system startup.
- Uses the current Windows account.
- Uses S4U without a stored password.
- Runs a fixed inline PowerShell command with profiles disabled, invoking `wsl.exe` by absolute path with fixed arguments.
- Treats the exact `Error code: Wsl/Service/MountDisk/WSL_E_DISK_ALREADY_MOUNTED` diagnostic on stdout as success. WSL's [service definitions](https://github.com/microsoft/WSL/blob/master/src/windows/service/inc/wslservice.idl) calculate its HRESULT as `0x80040319`, but the [CLI entry point](https://github.com/microsoft/WSL/blob/master/src/windows/wslc/core/Main.cpp) returns a generic failure code after printing the diagnostic. The wrapper decodes WSL's redirected UTF-16LE output and accepts only this exact diagnostic, not unrelated `-1` failures.
- Retries other failed mount attempts up to six times, 20 seconds apart.
- Logs each attempt and its WSL diagnostic to `<storage-directory>\wsl-mount-storage--<storage-name>.log`. The log retains the newest 128 complete lines in chronological order; logging failures produce a warning but do not change the mount result.
- Does not execute a user-editable script or load a PowerShell profile.
- Requires protection against unauthorized task modification: anyone permitted to change the task action can change what runs with its privileges. This is the same security boundary as invoking `wsl.exe` directly; such permission already allows replacing the action with another executable.

Re-running registration replaces the task with the same name.

## 2. Test on-demand invocation from ordinary WSL

From an ordinary Linux shell:

```bash
/mnt/c/Windows/System32/schtasks.exe /run /tn "WSL-Mount-Storage"
findmnt -no SOURCE,FSTYPE,OPTIONS /mnt/wsl/<storage-name>
```

Expected options include:

```text
compress=zstd:3,ssd,discard=async
```

The ordinary shell only requests execution of the existing task. It receives no administrator token.

From PowerShell, check the task's final result after it stops running:

```powershell
Get-ScheduledTask -TaskName 'WSL-Mount-Storage' |
    Select-Object TaskName, State
Get-ScheduledTaskInfo -TaskName 'WSL-Mount-Storage' |
    Select-Object LastRunTime, LastTaskResult
```

Expected: `Ready` and `0`. `267009` (`0x00041301`) means the task is still running; `4294967295` (`0xFFFFFFFF`) is the displayed form of `-1` and indicates failure. A successful `schtasks /run` response confirms only that the run request was accepted.

Inspect the mount-task log from PowerShell:

```powershell
Get-Content '<storage-directory>\wsl-mount-storage--<storage-name>.log'
```

Task Scheduler also records start/completion events in Event Viewer under `Applications and Services Logs > Microsoft > Windows > TaskScheduler > Operational`.

Running the same `schtasks /run` command when storage is already mounted still succeeds; the mount script treats `WSL_E_DISK_ALREADY_MOUNTED` as success. The task registration sets `MultipleInstances = IgnoreNew` (see `register-storage-mount-task.ps1`), so Task Scheduler ignores a new run request while an earlier instance of this task is still running instead of starting a second copy.

## 3. Add the distro boot hook

In every distro where automatic mounting is required:

```bash
sudo nano /etc/wsl.conf
```

Merge the contents of `wsl.conf.example`.

If `[boot]` already exists, add only its `command` line. Preserve existing settings such as `systemd=true`.

The resulting file may look like:

```ini
[boot]
systemd=true
command = /mnt/c/Windows/System32/schtasks.exe /run /tn "WSL-Mount-Storage"
```

The startup task handles Windows boot. The boot hook handles explicit `wsl --shutdown` followed by distro startup.

Distros without this hook can still use the storage whenever it is already mounted.

## 4. Verify explicit shutdown recovery

From PowerShell:

```powershell
wsl --shutdown
```

Open a distro containing the boot hook, then run:

```bash
findmnt -no SOURCE,FSTYPE,OPTIONS /mnt/wsl/<storage-name>
```

The storage should be mounted again.

Reboot Windows and remain at the sign-in screen briefly. After signing in, confirm that the log and `LastRunTime` show a mount before sign-in, then repeat the WSL mount check.

## Example downstream client readiness check

Workloads that depend on the storage should check live mount state rather than a marker file. `wait-for-storage.sh` is a minimal Bash example for another service or startup script to call from an ordinary WSL distro:

```bash
bash ./automount/wait-for-storage.sh /mnt/wsl/<storage-name>
```

It exits immediately if `/mnt/wsl/<storage-name>` is already a Btrfs mount. Otherwise it requests `WSL-Mount-Storage` through Task Scheduler and polls the live mountpoint every two seconds, returning `0` once mounted or `1` if the request is rejected or 60 seconds elapse. Run it from the repository root in WSL, or adapt its single mount-check loop into a dependent service's startup script.

## Privilege summary

| Component | Windows privilege | Linux privilege |
|---|---|---|
| Storage-mount task | Current account, elevated | Mount performed by WSL/Hyper-V services |
| Distro boot hook | Ordinary WSL interop call | WSL runs the hook as Linux root |
| Later interactive shells | Normal user session | Normal Linux user, not root |

## References

- [Microsoft: S4U task logon](https://learn.microsoft.com/en-us/windows/win32/taskschd/taskschedulerschema-logontype-principaltype-element)
- [Microsoft: Task Scheduler security contexts](https://learn.microsoft.com/en-us/windows/win32/taskschd/security-contexts-for-running-tasks)
- [Microsoft: wsl.conf boot command](https://learn.microsoft.com/en-us/windows/wsl/wsl-config#boot-settings)
- [Microsoft: Scheduled task principals](https://learn.microsoft.com/en-us/powershell/module/scheduledtasks/new-scheduledtaskprincipal)
- [WSL 2.0.0: session 0 support](https://github.com/microsoft/WSL/releases/tag/2.0.0)
