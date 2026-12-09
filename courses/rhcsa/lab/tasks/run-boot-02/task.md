---
id: run-boot-02
title: Report and change the default boot target
domain: operate
competency: run-boot
host: cp1
minutes: 4
difficulty: 1
kind: build
snapshot: true
---

## Task

Somebody changed the target that `cp1` boots into.

1. Write the full name of the target that `cp1` is configured to boot into **right now, before you change anything**, to the file `/opt/rhcsa/run-boot-02/jade-default.txt` (one line, for example `name.target`).
2. From the next boot on, `cp1` must start in the text-only multi-user target.

Do not reboot, and do not switch the running system to another target.

## Hints

### Hint 1

`systemctl` has one subcommand that prints the default target and one that sets it. Search `man systemctl` for `default`.

### Hint 2

`systemctl get-default` prints the name. Redirect it into the file before you change the setting.

### Hint 3

`sudo systemctl set-default multi-user.target` changes later boots only. `systemctl isolate` would change the running system, which is not asked here.

## Checks

- jade-default.txt names the target that was the default before the change
- The default boot target is multi-user.target

## Solution

```bash
systemctl get-default > /opt/rhcsa/run-boot-02/jade-default.txt
cat /opt/rhcsa/run-boot-02/jade-default.txt      # graphical.target
sudo systemctl set-default multi-user.target
systemctl get-default
ls -l /etc/systemd/system/default.target
```

Why it works: the default target is nothing more than the symbolic link `/etc/systemd/system/default.target`. systemd follows it at boot and starts everything that target wants. `set-default` replaces the link, so the change needs no reboot to be stored and has no effect on the running system. `graphical.target` is `multi-user.target` plus a display manager; on a server without one, booting into it looks the same, which is why the setup of this task is harmless. To change the running system you would use `systemctl isolate`, and to choose a target for one boot you would add `systemd.unit=<target>` to the kernel line in GRUB.
