---
id: run-boot-01
title: Reset a lost root password by interrupting the boot
domain: operate
competency: run-boot
host: w1
minutes: 20
difficulty: 3
kind: build
snapshot: true
---

## Task

Nobody knows the `root` password of `w1`, and the account is locked. Assume you cannot use `sudo` there: gain access to the machine during its boot and set a new password.

1. The password of `root` on `w1` must be `Zircon-4401-Reset`.
2. When you are done, `w1` must be running normally again with SELinux **enforcing**, and logging in as `root` with the new password must work.

This cannot be done over ssh. You need the **console of the `w1` virtual machine in the hypervisor** (the screen and keyboard of the VM), because the work happens in the boot loader, before the network exists. **Take a snapshot of `w1` first**: a mistake here can leave it unable to boot.

`w1` restarts during this task and is unreachable for a few minutes. Your own login (`student`, ssh key, `sudo`) is not affected.

## Hints

### Hint 1

The boot loader lets you edit a boot entry for one boot only: press `e` on the entry in the GRUB menu. The kernel arguments are on the line that starts with `linux`. An argument there can make the kernel start a plain shell instead of the normal system. Nothing you type there is saved.

### Hint 2

`init=/bin/bash` at the end of the `linux` line starts a root shell with the real root file system mounted read-only. `rd.break` stops earlier, in the initramfs, with the real system under `/sysroot`. In both cases you must make the file system writable before `passwd` can save anything.

### Hint 3

SELinux is not active in that shell, so the new `/etc/shadow` gets no proper label, and an enforcing system then refuses every login. Creating the empty file `/.autorelabel` makes the next boot relabel the whole file system and remove the file again. Wait for that to finish; it restarts the machine once more.

## Checks

- root on w1 has a usable password
- The root password on w1 is the one the task asks for
- SELinux on w1 is enforcing after the reset
- The relabel on w1 has finished and /.autorelabel is gone

## Solution

This procedure must be confirmed against the RHEL 10 documentation ("Changing and resetting the root password") before you rely on it in the exam. It has not been run on the lab machines.

1. Take a snapshot of `w1` in the hypervisor.
2. Open the console of the `w1` VM in the hypervisor and restart the machine (from `cp1`: `ssh w1 sudo reboot`).
3. When the GRUB menu appears, press a key to stop the countdown, select the first entry and press `e`.
4. Move to the line that starts with `linux`, go to its end (`Ctrl+e`) and append `init=/bin/bash`. If the line contains `console=ttyS0...`, delete that argument for this boot, otherwise the shell appears on the serial console and not on the screen.
5. Press `Ctrl+x` to boot. A prompt like `bash-5.2#` appears.

```bash
mount -o remount,rw /
passwd root                  # type Zircon-4401-Reset twice
touch /.autorelabel
exec /usr/lib/systemd/systemd
```

If the last command does not continue the boot, use `/usr/sbin/reboot -f` instead. The machine relabels all files, restarts by itself and comes up normally.

The older method, still described in much study material:

```bash
# append rd.break instead of init=/bin/bash, then:
mount -o remount,rw /sysroot
chroot /sysroot
passwd root
touch /.autorelabel
exit
exit
```

Afterwards, from `cp1`:

```bash
ssh w1 'sudo passwd -S root; getenforce; ls /.autorelabel'
ssh w1
su -                         # asks for the new password
```

Why it works: the boot loader passes arguments to the kernel, and anyone at the console can change them for one boot. `init=/bin/bash` tells the kernel to run a shell as the first process instead of systemd, so no login and no password is asked. The root file system is mounted read-only at that point, hence the remount. `passwd` writes a new `/etc/shadow`; because no SELinux policy is loaded in this shell the file ends up without the label `shadow_t`, and an enforcing system would not let the login programs read it. `/.autorelabel` is the flag that makes the next boot restore every label and then delete the flag. That is why the task is only finished when the file is gone and `getenforce` says `Enforcing`. Setting a password also unlocks the account.

Not verified on a real machine: whether RHEL 10 documents `init=/bin/bash` or `rd.break` as the supported method, and whether `rd.break` asks for the root password when the account is locked (in that case only `init=/bin/bash` works). Whether the cloud image shows the GRUB menu at all on the VM screen or hides it with a timeout of 0 or 1 second (try holding `Shift` or pressing `Esc` repeatedly right after the firmware screen). Whether the kernel line of the cloud image carries `console=ttyS0`, which sends the shell to the serial console. Whether `exec /usr/lib/systemd/systemd` continues the boot cleanly after `init=/bin/bash`. Which hash method `passwd` uses on the RHEL 10 family: the check compares SHA-512 hashes with `openssl`, other formats with the Python `crypt` module, and accepts any usable password if neither is possible.
