---
id: sys-sched-02
title: Run a script every day with a systemd timer
domain: deploy
competency: sys-sched
host: cp1
minutes: 12
difficulty: 2
kind: build
snapshot: false
---

## Task

On `cp1` the script `/opt/rhcsa/sys-sched-02/bin/rowan-sweep.sh` must run once a day, scheduled by systemd instead of cron.

1. Create a service unit named `rowan-sweep.service` in `/etc/systemd/system` that runs the script once and then ends.
2. Create a timer unit named `rowan-sweep.timer` in `/etc/systemd/system` that starts that service **every day at 03:20**.
3. The timer must be active now and be started at every boot.

You can test the service by hand with `sudo systemctl start rowan-sweep.service`: each run adds a line to `/opt/rhcsa/sys-sched-02/rowan-sweep.log`.

## Hints

### Hint 1

Two small files. The service says what to run (`[Service]`, `ExecStart=`); the timer says when (`[Timer]`, `OnCalendar=`). A timer starts the service with the same name unless told otherwise. `man systemd.timer` and `man systemd.time` have the syntax; `systemctl cat fstrim.timer` shows a real pair.

### Hint 2

A program that runs and ends is `Type=oneshot`. The calendar format is `DayOfWeek Year-Month-Day Hour:Minute:Second`; `systemd-analyze calendar "*-*-* 03:20:00"` tells you when an expression fires next.

### Hint 3

You enable the timer, not the service: the timer needs an `[Install]` section with `WantedBy=timers.target`. After writing the files: `sudo systemctl daemon-reload`, then `sudo systemctl enable --now rowan-sweep.timer`, then `systemctl list-timers`.

## Checks

- rowan-sweep.service runs /opt/rhcsa/sys-sched-02/bin/rowan-sweep.sh
- rowan-sweep.timer starts rowan-sweep.service every day at 03:20
- rowan-sweep.timer is enabled
- rowan-sweep.timer is active

## Solution

`/etc/systemd/system/rowan-sweep.service`:

```ini
[Unit]
Description=Rowan sweep

[Service]
Type=oneshot
ExecStart=/opt/rhcsa/sys-sched-02/bin/rowan-sweep.sh
```

`/etc/systemd/system/rowan-sweep.timer`:

```ini
[Unit]
Description=Run the rowan sweep every day at 03:20

[Timer]
OnCalendar=*-*-* 03:20:00
Persistent=true

[Install]
WantedBy=timers.target
```

```bash
sudo systemctl daemon-reload
sudo systemctl start rowan-sweep.service        # test run
cat /opt/rhcsa/sys-sched-02/rowan-sweep.log
sudo systemctl enable --now rowan-sweep.timer
systemctl list-timers rowan-sweep.timer
```

Why it works: a timer unit is a schedule that activates another unit, by default the service with the same name. The service has no `[Install]` section because nothing should start it at boot; the timer has one, and `timers.target` is what pulls timers in during boot. `enable` creates that link, `--now` also starts the timer, which is what puts the next run on the list. `OnCalendar=*-*-* 03:20:00` means any date at that time (`03:20` alone is accepted too). `Persistent=true` is optional: it runs a missed job after the machine was off at 03:20.

Not verified on a real machine: that `systemctl show -p TimersCalendar` prints the schedule in the normalized form `OnCalendar=*-*-* 03:20:00`, which the check relies on; and that SELinux lets systemd execute the script under `/opt/rhcsa/sys-sched-02/bin/` (the setup labels it `bin_t` with `restorecon`).
