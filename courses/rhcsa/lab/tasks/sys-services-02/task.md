---
id: sys-services-02
title: Add a kernel argument to every boot entry
domain: deploy
competency: sys-services
host: cp1
minutes: 6
difficulty: 2
kind: build
snapshot: true
---

## Task

The security team wants a larger audit queue during boot on `cp1`.

1. Add the kernel argument `audit_backlog_limit=8192` to **every** boot entry of the machine, so that it is used whichever kernel is booted.
2. Keep all other kernel arguments as they are, and do not change which kernel boots by default.

Do not reboot. The argument is harmless: the machine boots the same with or without it.

## Hints

### Hint 1

On RHEL each boot entry is a small file in `/boot/loader/entries/`, with an `options` line that holds the kernel arguments. You do not edit those files by hand: one tool changes all of them.

### Hint 2

`sudo grubby --info=ALL` prints every entry with its `args=`. `man grubby` has an example for adding an argument under `--update-kernel`.

### Hint 3

`--update-kernel=ALL` selects every entry, `--args="..."` adds arguments and `--remove-args="..."` takes them away.

## Checks

- Every boot entry has the kernel argument audit_backlog_limit=8192
- No boot entry has the argument twice or with another value
- The default kernel is unchanged

## Solution

```bash
sudo grubby --info=ALL | grep -E '^(kernel|args)'
sudo grubby --update-kernel=ALL --args="audit_backlog_limit=8192"
sudo grubby --info=ALL | grep '^args'
sudo grubby --default-kernel
```

Why it works: the kernel reads its arguments from the command line that the boot loader hands over, and that line comes from the `options` of the chosen boot entry. `grubby --update-kernel=ALL` rewrites that line in every entry, which is why a check with `grubby --info=ALL` proves the result without a reboot; `cat /proc/cmdline` shows the arguments of the running kernel and only changes after the next boot. To undo: `sudo grubby --update-kernel=ALL --remove-args="audit_backlog_limit"`.

Not verified on a real machine: that `grubby --update-kernel=ALL` on RHEL 10 also records the argument for kernels installed later (in `/etc/kernel/cmdline`); the check does not look at that. If `grubby` is missing, `sudo dnf install grubby` provides it (the setup installs it).
