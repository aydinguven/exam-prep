---
id: sys-sched-03
title: Schedule a one-time job for a user
domain: deploy
competency: sys-sched
host: cp1
minutes: 5
difficulty: 1
kind: build
snapshot: false
---

## Task

On `cp1` the user `garnet` exists, and so does the script `/opt/rhcsa/sys-sched-03/garnet-audit.sh`.

1. The script must run **once**, at **12:00 on 1 January 2031**, as the user `garnet`. It must not be a repeating job.
2. The job must belong to `garnet`: it shows up in that user's own queue of pending jobs, and it is the only job there.

## Hints

### Hint 1

Repeating jobs are for `cron`. A job that runs one time at a given moment is queued with `at`. `man at` lists the ways to write the time and the date.

### Hint 2

`at` reads the commands to run from standard input, so `echo <command> | at <time> <date>` works without typing into its prompt. The job belongs to whoever calls `at`: use `sudo -u <user>`.

### Hint 3

`sudo atq` lists the pending jobs of all users with their number, time and owner. `sudo at -c <number>` prints what a job will run; the command is at the very end. `atrm <number>` removes a job.

## Checks

- The user garnet has exactly one job in the at queue
- The job is due at 12:00 on 1 January 2031
- The job runs /opt/rhcsa/sys-sched-03/garnet-audit.sh

## Solution

```bash
echo /opt/rhcsa/sys-sched-03/garnet-audit.sh | sudo -u garnet at 12:00 2031-01-01
sudo atq
sudo at -c "$(sudo atq | awk '$NF == "garnet" { print $1 }')" | tail -n 3
```

Typed at the prompt instead: `sudo -u garnet at noon Jan 1 2031`, then the path of the script, Enter, and `Ctrl+d` to finish.

Why it works: `at` stores the commands together with the current directory and the environment in a file under `/var/spool/at`, and the `atd` service runs that file once when its time has come, as the user who queued it. That is why the job has to be created as `garnet` and not as root. The time comes first and the date after it; without a date `at` takes the next time that hour occurs. `atq` shows only your own jobs unless you are root. If a wrong job got in, `sudo atrm <number>` removes it. Who may use `at` at all is decided by `/etc/at.allow` and `/etc/at.deny`.

Not verified on a real machine: that `at` on the RHEL 10 family accepts the date in the form `2031-01-01` (the forms `MMDDYY`, `MM/DD/YY`, `DD.MM.YY` and `Jan 1 2031` are in `man at`), and that `atq` prints the due time as `Wed Jan  1 12:00:00 2031` with the user name in the last column, which the checks rely on.
