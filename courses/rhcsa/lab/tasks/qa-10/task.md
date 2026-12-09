---
id: qa-10
title: Recommended tuning profile and the priority of a process
domain: operate
competency: run-proc
host: cp1
minutes: 7
difficulty: 2
kind: build
snapshot: false
---

## Task

On `cp1`:

1. The system uses the tuning profile that is recommended for it. It must still be the profile after a reboot.
2. The running process `seine-calc`, started from `/opt/rhcsa/qa-10`, has a nice value of **12**. It is still the same process: it has not been stopped or started again.

## Hints

### Hint 1

`tuned-adm` has subcommands that show the active profile, name the recommended one and switch to a profile. The `tuned` service applies the chosen profile at every boot.

### Hint 2

`pgrep -af seine-calc` shows the process with its PID. `ps -o pid,ni,cmd -p <pid>` shows the nice value.

### Hint 3

`renice` changes the nice value of a process that is already running; `nice` only works when starting one.

## Checks

- The active tuning profile is the recommended one and tuned starts at boot
- The seine-calc process that setup started is still running, with a nice value of 12

## Solution

```bash
tuned-adm active
tuned-adm recommend
sudo tuned-adm profile "$(tuned-adm recommend)"
tuned-adm active
systemctl is-enabled tuned

sudo renice -n 12 -p "$(pgrep -f /opt/rhcsa/qa-10/seine-calc)"
ps -o pid,ni,cmd -p "$(pgrep -f /opt/rhcsa/qa-10/seine-calc)"
```

Why it works: `tuned-adm recommend` looks at the machine (a virtual machine gets `virtual-guest`) and prints the profile that fits it. `tuned-adm profile` applies a profile now and records it in `/etc/tuned/active_profile`, and the enabled `tuned` service applies it again at each boot. The nice value runs from -20 (most favoured) to 19; `renice` changes it for a living process, and raising it is always allowed for root. The second item is about a running process, which a reboot ends: have this task checked before you rehearse a reboot.

Not verified on a real machine: that `renice -n 12` sets an absolute value of 12 on the util-linux version in RHEL 10 (it does on current versions; `renice 12 -p PID` is the older spelling), and the exact wording `Current active profile: NAME` of `tuned-adm active`, which the check reads.
