---
id: sys-sched
title: Scheduling with at, cron and systemd timers
domain: deploy
competency: sys-sched
order: 1
minutes: 25
---

## The idea

Three tools run a command later without you being logged in:

| Tool | Runs | Configured in | Service |
|---|---|---|---|
| `at` | once, at a given time | a queue (`atq`) | `atd` |
| `cron` | again and again, on a schedule | crontab files | `crond` |
| systemd timer | again and again, or once | two unit files | systemd itself |

Pick the one the task names. If it says "once", it is `at`. If it says "timer unit", it is systemd.

## at: run once

```bash
echo '/usr/local/bin/backup.sh' | at 23:30           # today at 23:30 (tomorrow if that has passed)
echo 'touch /tmp/done' | at now + 10 minutes
at 09:00 tomorrow                                    # interactive: type commands, end with Ctrl-D
atq                                                  # the queue: job number, time, user
at -c 3                                              # what job 3 will run
atrm 3                                               # remove job 3
systemctl is-active atd
```

Who may use `at`: if `/etc/at.allow` exists, only the users listed in it. If it does not exist, everybody except the users in `/etc/at.deny`. One user name per line. So to block one user, add the name to `/etc/at.deny`; creating `/etc/at.allow` would lock out everybody else.

## cron: run on a schedule

Each user has a crontab. Edit it with `crontab`, never by opening the file under `/var/spool/cron/`.

```bash
crontab -e                       # edit your own crontab
crontab -l                       # show it
sudo crontab -e -u hazel         # another user's crontab
sudo crontab -l -u hazel
echo '30 2 * * 1-5 /opt/app/report.sh' | sudo crontab -u hazel -    # replace it from standard input
crontab -r                       # delete the whole crontab: no question asked
```

A line has five time fields and then the command:

```text
# minute  hour  day-of-month  month  day-of-week  command
  30      2     *             *      1-5          /opt/app/report.sh
```

| Schedule | Meaning |
|---|---|
| `30 2 * * 1-5` | 02:30, Monday to Friday |
| `*/15 * * * *` | every 15 minutes |
| `0 8,20 * * *` | at 08:00 and at 20:00 |
| `0 0 1 * *` | midnight on the first of every month |
| `15 6 * * 0` | Sundays at 06:15 (0 and 7 are both Sunday) |

Order to remember: minute first, then hour. A `*` in the minute field means every minute, so "at 2 o'clock" is `0 2 * * *`, not `* 2 * * *`.

System crontabs are `/etc/crontab` and files in `/etc/cron.d/`. They have one extra field, the user, before the command:

```text
30 2 * * 1-5  root  /opt/app/report.sh
```

Scripts dropped into `/etc/cron.hourly/`, `/etc/cron.daily/`, `/etc/cron.weekly/` or `/etc/cron.monthly/` run at those intervals; they must be executable. `/etc/cron.allow` and `/etc/cron.deny` work like the `at` files.

cron runs commands with a short `PATH` and no terminal. Use full paths, and redirect output if you want to keep it: `>> /var/log/report.log 2>&1`. See what ran with `sudo journalctl -u crond`.

## systemd timers

A timer is a pair of units with the same name: `NAME.service` says what to run, `NAME.timer` says when. Both go in `/etc/systemd/system/`.

`/etc/systemd/system/sweep.service`:

```ini
[Unit]
Description=Sweep old files

[Service]
Type=oneshot
ExecStart=/usr/local/bin/sweep.sh
```

`/etc/systemd/system/sweep.timer`:

```ini
[Unit]
Description=Run sweep every day at 03:20

[Timer]
OnCalendar=*-*-* 03:20:00
Persistent=true

[Install]
WantedBy=timers.target
```

```bash
sudo systemctl daemon-reload                 # after creating or editing unit files
sudo systemctl start sweep.service           # test the job once, now
sudo systemctl enable --now sweep.timer      # enable and start the TIMER, not the service
systemctl list-timers sweep.timer            # next and last run
```

The service has no `[Install]` section because nothing enables it: the timer starts it. `Persistent=true` runs a job that was missed while the machine was off.

`OnCalendar` takes `DayOfWeek Year-Month-Day Hour:Minute:Second`, and parts can be left out:

| Value | Meaning |
|---|---|
| `*-*-* 03:20:00` or `03:20` | every day at 03:20 |
| `Mon..Fri 02:30` | weekdays at 02:30 |
| `*:0/15` | every 15 minutes |
| `hourly`, `daily`, `weekly` | at the start of each hour, day, week |

Test an expression before you trust it: `systemd-analyze calendar 'Mon..Fri 02:30'` prints the next time it fires, or an error.

Timers can also count from an event instead of the clock: `OnBootSec=10min` (after boot) and `OnUnitActiveSec=1h` (after the service last started).

## Exam traps

| Symptom | Cause | Fix |
|---|---|---|
| Job runs 60 times in one hour | `*` in the minute field | Put a number there |
| Line in `/etc/cron.d/` never runs | User field missing | Add the user before the command |
| User crontab line fails with "command not found" | A user field was added where none belongs | Remove it: user crontabs have five fields and the command |
| Timer is gone after reboot | Started but not enabled | `systemctl enable --now NAME.timer` |
| "Unit NAME.timer not found" | No `daemon-reload` after writing the file | `sudo systemctl daemon-reload` |
| Timer cannot be enabled | `[Install]` with `WantedBy=timers.target` missing | Add it to the timer |
| Timer fires, service fails | Script not executable, or wrong path in `ExecStart` | `systemctl status NAME.service`, `chmod +x` |
| Runs on more days than wanted | Day-of-month and day-of-week both set: cron runs when either matches | Leave one of them as `*` |

- The task says whose job it is. `sudo crontab -e` edits root's crontab, not yours.
- `at` and cron need their services: `systemctl is-enabled atd crond`.

## Find it on the system

- `man 5 crontab`: the five fields with examples. `/etc/crontab` has a diagram of them in its comments.
- `man at` (time formats, and the allow and deny files)
- `man systemd.timer` (the `[Timer]` options) and `man systemd.time` (calendar expressions, with a long list of examples)
- `systemctl cat systemd-tmpfiles-clean.timer` or any unit from `systemctl list-timers --all`: a working timer to copy from.
- Not verified on a real machine: that `/etc/at.deny` exists and `/etc/at.allow` does not on a fresh RHEL 10; look with `ls -l /etc/at.*` and check this with `man at`.

## Try it

On `cp1`.

```bash
echo 'date > /tmp/try-at.txt' | at now + 1 minute
atq
cat /etc/crontab
echo '* * * * * root date >> /tmp/try-cron.txt' | sudo tee /etc/cron.d/try-cron
systemd-analyze calendar 'Mon..Fri 02:30'
systemd-analyze calendar '*:0/15'
systemctl list-timers --all
systemctl cat systemd-tmpfiles-clean.timer
sleep 90; cat /tmp/try-at.txt /tmp/try-cron.txt
sudo rm -f /etc/cron.d/try-cron /tmp/try-at.txt /tmp/try-cron.txt
```

Then do the tasks for this topic.
