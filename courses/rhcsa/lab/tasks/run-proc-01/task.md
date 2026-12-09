---
id: run-proc-01
title: Kill a runaway process, renice another and set a tuning profile
domain: operate
competency: run-proc
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
---

## Task

`cp1` feels slow. Two processes that belong to `root` were started a moment ago: `betelgeuse` and `capella`.

1. `betelgeuse` is using a whole CPU and does nothing useful. Find it and terminate it.
2. `capella` must **keep running** (do not stop or restart it), but with lower priority: change its nice value to **10**.
3. Set the system tuning profile to `powersave`. The tuning service must be running and must start at boot, so that the profile is applied again after a reboot.

## Hints

### Hint 1

`top` sorts by CPU use and shows the PID, the nice value (column `NI`) and the command name. `pgrep -l <name>` and `ps -eo pid,ni,pcpu,comm --sort=-pcpu | head` give the same without the full-screen view.

### Hint 2

`kill <PID>` asks a process to end (signal 15, TERM); `kill -9 <PID>` forces it. `renice -n <value> -p <PID>` changes the nice value of a process that is already running. Both need `sudo` for processes of another user.

### Hint 3

`tuned-adm list` shows the profiles, `tuned-adm active` the current one, `sudo tuned-adm profile <name>` switches. The service behind it is `tuned`.

## Checks

- No process named betelgeuse is running
- The original capella process is still running
- The nice value of capella is 10
- The active tuned profile is powersave
- The tuned service is running and enabled at boot

## Solution

```bash
ps -eo pid,ni,pcpu,comm --sort=-pcpu | head -n 5
sudo pkill betelgeuse                    # or: sudo kill <PID>
sudo renice -n 10 -p "$(pgrep -o -x capella)"
ps -o pid,ni,comm -p "$(pgrep -o -x capella)"
sudo systemctl enable --now tuned
sudo tuned-adm profile powersave
tuned-adm active
```

Why it works: `kill` and `pkill` send a signal. The default, TERM, lets the process clean up and exit; `-9` (KILL) is for a process that ignores TERM. The nice value runs from -20 (highest priority) to 19 (lowest), and a new process starts at 0. `renice` changes it for a running process, so nothing has to be restarted and the PID stays the same; `nice -n 10 <command>` is for starting a new process with that value. Any user can make their own processes nicer, but only root can lower the value or touch another user's processes. `tuned-adm profile` applies the profile now and writes its name to `/etc/tuned/active_profile`; the `tuned` service reads that file at boot, which is why the service must be enabled for the setting to survive a reboot. `tuned-adm recommend` prints the profile Red Hat suggests for the machine.

Not verified on a real machine: that `tuned-adm active` prints `Current active profile: powersave` in exactly that form on the RHEL 10 family, and that the two background processes started by `setup.sh` show the names `betelgeuse` and `capella` in `ps` and `top` (they are bash scripts started by path, which normally gives the script name).
