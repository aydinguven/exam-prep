---
id: qa-15
title: A cron job for a user and a systemd timer
domain: deploy
competency: sys-sched
host: cp1
minutes: 10
difficulty: 2
kind: build
snapshot: false
---

## Task

On `cp1`, the user `tagus` and the service unit `tagus-sweep.service` exist.

1. A cron job of the user `tagus` runs `/usr/bin/logger tagus-heartbeat` every day at **14:23**.
2. A systemd timer unit `tagus-sweep.timer` starts `tagus-sweep.service` every day at **03:15**.
3. The timer is active now and is active again after a reboot.

`tagus-sweep.service` stays as it is.

## Hints

### Hint 1

`crontab -e -u <user>` edits the table of another user when run as root. The five time fields are minute, hour, day of month, month, day of week; `man 5 crontab` has examples.

### Hint 2

A timer is a unit file in `/etc/systemd/system/` with a `[Timer]` section holding `OnCalendar=` and an `[Install]` section with `WantedBy=timers.target`. A timer starts the service of the same name unless `Unit=` says otherwise. `man systemd.timer` and `man systemd.time` describe the format.

### Hint 3

`systemd-analyze calendar "*-*-* 03:15:00"` shows when an expression fires next. You enable and start the timer, not the service.

## Checks

- User tagus has a cron job that runs /usr/bin/logger tagus-heartbeat at 14:23 every day
- Timer tagus-sweep.timer exists and triggers tagus-sweep.service
- The timer fires every day at 03:15
- The timer is enabled and active

## Solution

```bash
echo '23 14 * * * /usr/bin/logger tagus-heartbeat' | sudo crontab -u tagus -
sudo crontab -l -u tagus

sudo tee /etc/systemd/system/tagus-sweep.timer >/dev/null <<'EOF'
[Unit]
Description=Run tagus-sweep every day at 03:15

[Timer]
OnCalendar=*-*-* 03:15:00

[Install]
WantedBy=timers.target
EOF
sudo systemctl daemon-reload
sudo systemctl enable --now tagus-sweep.timer
systemctl list-timers tagus-sweep.timer
```

Piping into `crontab -u tagus -` replaces the whole table, which is fine for a user without one; `sudo crontab -e -u tagus` is the interactive way.

Why it works: each user has a cron table under `/var/spool/cron/`, and `crond` runs its lines with that user's identity. A timer unit is the systemd counterpart: `OnCalendar=` names points in time and the timer starts the service with the same base name. `enable` creates the link in `timers.target.wants` that brings the timer back at boot and `--now` starts it for the current boot. The service itself stays disabled; it runs only when the timer fires.

Not verified on a real machine: the check compares the output of `systemd-analyze calendar --iterations=3` for your `OnCalendar=` value with that of `*-*-* 03:15:00`; the option exists in the systemd version of RHEL 10 as far as known, but the comparison has not been run. Also not verified: that `cronie` is already on the cloud image (setup installs it if not).
