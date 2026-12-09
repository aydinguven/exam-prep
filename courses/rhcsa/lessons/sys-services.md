---
id: sys-services
title: Services at boot, default target, time service and the bootloader
domain: deploy
competency: sys-services
order: 2
minutes: 25
---

## The idea

**systemd** is the first process of the system. It starts everything else from **units**: a `.service` unit is a program that runs in the background, and a `.target` unit is a named group of units that describes a state of the machine, such as "multi-user, no graphics".

Two questions are separate for every service, and the exam asks both:

- Is it running **now**? (`start`, `stop`)
- Will it start **at boot**? (`enable`, `disable`)

Before systemd there is the **bootloader**, GRUB 2. It loads the kernel and hands it a line of **kernel arguments**. The time service, `chronyd`, is an ordinary service with one configuration file.

Installing and updating software is also listed under this exam domain. It has its own lesson, "RPM repositories and packages".

## Start, stop, enable, mask

```bash
systemctl status sshd                    # running? enabled? last log lines
sudo systemctl start httpd               # now
sudo systemctl stop httpd
sudo systemctl restart httpd             # stop and start
sudo systemctl reload httpd              # reread the configuration without stopping
sudo systemctl enable httpd              # at boot
sudo systemctl disable httpd
sudo systemctl enable --now httpd        # at boot and now
sudo systemctl disable --now httpd       # not at boot and stop now
systemctl is-active httpd; systemctl is-enabled httpd
```

`enable` creates a link in a `.wants` directory under `/etc/systemd/system/`, so the unit is pulled in at boot. It does not start anything unless you add `--now`.

A disabled service can still be started by hand or by another unit. To make starting impossible, **mask** it:

```bash
sudo systemctl mask --now cups           # link to /dev/null: cannot be started at all
sudo systemctl unmask cups
```

| `is-enabled` says | Meaning |
|---|---|
| `enabled` | starts at boot |
| `disabled` | does not start at boot, can be started by hand |
| `masked` | cannot be started |
| `static` | has no `[Install]` section: started only by other units |

Find units with `systemctl list-units --type=service` (loaded now) and `systemctl list-unit-files --type=service` (everything installed, with its state).

## Default target

The **default target** is the state the machine boots into.

```bash
systemctl get-default                             # multi-user.target or graphical.target
sudo systemctl set-default multi-user.target      # text mode at the next boot
sudo systemctl set-default graphical.target       # graphical login at the next boot
sudo systemctl isolate multi-user.target          # switch now, without a reboot
```

`set-default` only changes the link `/etc/systemd/system/default.target`, so it takes effect at the next boot. `isolate` changes the running system and stops what the new target does not need. Choosing a target at the GRUB menu (`systemd.unit=rescue.target`) is in the boot lesson.

## Time service

`chronyd` keeps the clock in step with NTP servers. Its sources are in `/etc/chrony.conf`:

```text
server w2 iburst
pool 2.almalinux.pool.ntp.org iburst
```

The `pool` line is the one the system came with and differs per system (`2.rhel.pool.ntp.org` on RHEL, `2.rocky.pool.ntp.org` on Rocky Linux).

`server` is one machine, `pool` is a name that stands for several. `iburst` makes the first synchronization fast. To use only the server a task names, put `#` in front of the other `server` and `pool` lines.

```bash
sudo vim /etc/chrony.conf
sudo systemctl restart chronyd            # the file is read at start
sudo systemctl enable chronyd
chronyc sources -v                        # ^* marks the source in use
chronyc tracking                          # offset from the reference
timedatectl                               # time zone, "System clock synchronized", "NTP service"
sudo timedatectl set-timezone Europe/Amsterdam
sudo timedatectl set-ntp true             # enables and starts the time service
```

## The bootloader

Each installed kernel has one boot entry, a small file in `/boot/loader/entries/`. `grubby` reads and changes these entries, and it is the method to use for kernel arguments.

```bash
sudo grubby --info=ALL                               # every entry: kernel, args, title
sudo grubby --info=DEFAULT
sudo grubby --default-kernel                         # which kernel boots by default
sudo grubby --update-kernel=ALL --args="audit_backlog_limit=8192"
sudo grubby --update-kernel=ALL --remove-args="quiet"
sudo grubby --update-kernel=DEFAULT --args="console=ttyS0"
sudo grubby --set-default /boot/vmlinuz-6.12.0-55.el10.x86_64    # a path from --info=ALL
cat /proc/cmdline                                    # arguments of the RUNNING kernel
```

A change shows in `grubby --info` at once, and in `/proc/cmdline` only after a reboot. `--args` with an argument that already exists replaces its value.

Settings of GRUB itself, such as the menu timeout, are in `/etc/default/grub`. After editing it, rebuild the configuration:

```bash
sudo vim /etc/default/grub                           # for example GRUB_TIMEOUT=10
sudo grub2-mkconfig -o /boot/grub2/grub.cfg
```

That file also has a `GRUB_CMDLINE_LINUX` line with kernel arguments. Not verified on a real machine: whether kernels installed later take their arguments from it or from `/etc/kernel/cmdline`, and whether `grub2-mkconfig` on RHEL 10 rewrites the arguments of existing boot entries without the option `--update-bls-cmdline`; check this with `man grub2-mkconfig`. With `grubby` the question does not come up.

## Exam traps

| Symptom | Cause | Fix |
|---|---|---|
| Service runs now, not after reboot | `start` without `enable` | `systemctl enable --now NAME` |
| Service is enabled but not running | `enable` without `--now` | `systemctl start NAME` |
| "Unit is masked" | Somebody masked it | `systemctl unmask NAME`, then enable and start |
| `chronyc sources` still shows the old servers | `chronyd` not restarted | `systemctl restart chronyd` |
| Still boots to the graphical login | `isolate` used instead of `set-default` | `systemctl set-default multi-user.target` |
| Kernel argument missing after a kernel update | Added to one entry only | `--update-kernel=ALL` |
| `/proc/cmdline` does not show the new argument | It shows the running kernel | Verify with `grubby --info=ALL` |

- A typo in a kernel argument can stop the boot. Copy the argument from the task and read the `args=` line back.
- `systemctl status` output ends with log lines: when a service does not start, the reason is usually right there, or in `journalctl -u NAME`.
- "Network services start at boot" is the same `enable`: for example `sudo systemctl enable --now sshd`.

## Find it on the system

- `man systemctl` (search for "mask" and "set-default"), `man systemd.special` (what each target is)
- `man chrony.conf` (`server`, `pool`, `iburst`), `man chronyc`, `man timedatectl`
- `man grubby`: short, with every option used above. `grubby --help` is shorter still.
- `/etc/default/grub` and `ls /boot/loader/entries/` show the current bootloader settings.
- `man kernel-command-line` and `man bootparam` describe common kernel arguments.

## Try it

On `cp1`. Do not change the default target or the kernel arguments outside a task.

```bash
systemctl get-default
systemctl is-enabled sshd chronyd firewalld
chronyc sources -v; timedatectl
sudo grubby --info=DEFAULT; cat /proc/cmdline
grep -v '^#' /etc/default/grub

printf '[Service]\nExecStart=/usr/bin/sleep infinity\n[Install]\nWantedBy=multi-user.target\n' | sudo tee /run/systemd/system/try-sleep.service
sudo systemctl daemon-reload
sudo systemctl enable --now try-sleep; systemctl is-enabled try-sleep; systemctl is-active try-sleep
sudo systemctl mask --now try-sleep; ls -l /etc/systemd/system/try-sleep.service
sudo systemctl start try-sleep              # fails: unit is masked
sudo systemctl unmask try-sleep
sudo systemctl disable --now try-sleep
sudo rm /run/systemd/system/try-sleep.service; sudo systemctl daemon-reload
```

Then do the tasks for this topic.
