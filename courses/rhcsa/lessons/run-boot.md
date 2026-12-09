---
id: run-boot
title: Boot, targets and getting into a system at boot
domain: operate
competency: run-boot
order: 1
minutes: 25
---

## The idea

The firmware loads the boot loader (GRUB). GRUB loads the kernel and a small temporary root file system, the **initramfs**. The kernel mounts the real root file system read-only and starts `systemd`, which mounts everything else and starts the services.

systemd groups units into **targets**. A target is a named state of the machine, such as "network services running, no desktop".

| Target | State |
|---|---|
| `multi-user.target` | All services, text login. The normal state of a server. |
| `graphical.target` | The same plus a graphical login. |
| `rescue.target` | Local file systems mounted, almost no services, a root shell on the console. |
| `emergency.target` | Only the root file system, read-only. For a system that cannot mount the rest. |
| `poweroff.target`, `reboot.target` | Shut down, restart. |

The GRUB menu and the password reset need the VM console of your hypervisor, not ssh.

## Shut down and reboot

```bash
sudo systemctl reboot              # restart now
sudo systemctl poweroff            # shut down and power off
sudo shutdown -r +5 "Kernel update"   # reboot in 5 minutes, warn logged-in users
sudo shutdown -h 22:00             # power off at 22:00
sudo shutdown -c                   # cancel a planned shutdown
```

## Change the target

```bash
systemctl get-default                        # target the machine boots into
systemctl list-units --type=target           # targets active now
sudo systemctl isolate multi-user.target     # switch now: stops what the target does not want
sudo systemctl set-default multi-user.target # for every later boot
```

`isolate` changes the running system only. `set-default` changes later boots only. In the lab, do not isolate `rescue.target` or `emergency.target` over ssh: your session ends, and both ask for the `root` password, which the lab machines do not have.

To choose a target **for one boot**, do it at the GRUB menu:

1. Reboot and, when the menu shows, move with the arrow keys to stop the countdown.
2. With the first entry selected, press `e`.
3. Go to the line that starts with `linux` and press `End` (or `Ctrl+e`).
4. Add a space and `systemd.unit=rescue.target` (or `emergency.target`, `multi-user.target`).
5. Press `Ctrl+x` to boot.

The edit is not saved. The next boot is normal again.

## Reset a lost root password

This is the objective "interrupt the boot process in order to gain access to a system". The idea: stop the boot before anything asks for a password, make the root file system writable, set a new password, and let SELinux repair the label of the changed file.

The exact procedure has changed between RHEL releases, and nothing here has been run on a RHEL 10 machine. Before the exam, confirm it against the chapter on changing and resetting the root password in the RHEL 10 documentation, and practise it until it works on your VM. Two methods exist. Do not mix their steps.

**Take a snapshot first** (the Lab setup page shows how), and use `w1` so that `cp1` stays untouched. A typing mistake here can leave a machine that does not boot. Open the VM console in the hypervisor, reboot, and edit the first GRUB entry as described above.

**Method A: `init=/bin/bash`.** This is believed to be the one the RHEL 10 documentation describes (not verified). At the end of the `linux` line add `init=/bin/bash` and press `Ctrl+x`. The kernel starts a shell instead of systemd.

```bash
mount -o remount,rw /        # the root file system starts read-only
passwd                       # type the new root password twice
touch /.autorelabel          # tell SELinux to relabel at the next boot
exec /sbin/init              # continue the boot (or: /usr/sbin/reboot -f)
```

**Method B: `rd.break`.** At the end of the `linux` line add `rd.break` and press `Ctrl+x`. The boot stops inside the initramfs, and the real system is mounted read-only under `/sysroot`.

```bash
mount -o remount,rw /sysroot
chroot /sysroot              # make /sysroot the root directory of this shell
passwd
touch /.autorelabel
exit                         # leave the chroot
exit                         # leave the initramfs shell, the boot continues
```

On some releases `rd.break` asks for the `root` password or says the account is locked, which defeats the purpose. If that happens, use method A.

Why the relabel: in both methods no SELinux policy is loaded, so the new `/etc/shadow` that `passwd` writes gets no proper label, and after a normal boot nobody could log in. The empty file `/.autorelabel` makes the next boot relabel every file and then reboot once more. That takes a few minutes. Do not interrupt it.

| Symptom | Cause | Fix |
|---|---|---|
| `passwd: Authentication token manipulation error` | File system still read-only | Run the `mount -o remount,rw` line. |
| Nothing appears after `Ctrl+x` | Output goes to a serial console | On the `linux` line remove `console=ttyS0...` arguments, or open the serial console. Not verified for the lab image. || No GRUB menu at boot | Menu hidden or timeout 0 | Press `Esc` or hold `Shift` right after power-on. Not verified for the lab image. |

Afterwards, roll `w1` back to the snapshot so that `root` has no password again, as the lab expects.

## Exam traps

- Do the password reset first at the exam if it is asked: without `root` access nothing else can be done.
- The keyboard layout at this early stage may be US English. Choose a test password without `y`, `z` or symbols.
- `touch /.autorelabel` has a dot and sits in `/`. In method B, create it inside the chroot.
- Removing `rhgb quiet` from the `linux` line shows the boot messages, which helps when something hangs.
- A task that says "boots into" wants `set-default`, not `isolate`.

## Find it on the system

- `man systemd.special` describes every target. `man bootup` shows the order.
- `man systemctl`: search `/isolate` and `/set-default`.
- `man kernel-command-line` lists `systemd.unit=`, `man 7 bootparam` lists `init=`, and `man dracut.cmdline` lists `rd.break`. Check with `man -k` that these pages are installed.
- `man shutdown`.

## Try it

Safe over ssh on `cp1`, as `student`:

```bash
systemctl get-default
systemctl list-units --type=target
cat /proc/cmdline
who -b
ssh w1 sudo systemctl reboot
sleep 60; ssh w1 uptime
```

Then, on the VM console of `w1` and with a snapshot taken: boot once with `systemd.unit=multi-user.target` added at GRUB to practise the editing, and after that do the password reset from start to finish. This topic has no tasks.
