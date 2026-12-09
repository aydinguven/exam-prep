---
id: run-proc-02
title: Apply the recommended tuning profile and start a program with a nice value
domain: operate
competency: run-proc
host: cp1
minutes: 6
difficulty: 1
kind: build
snapshot: false
---

## Task

Work on `cp1`.

1. The system must use the tuning profile that the tuning service itself **recommends** for this machine. The profile must be applied again after a reboot.
2. Write the name of that profile to `/opt/rhcsa/run-proc-02/malachite-profile.txt` (the name only, on one line).
3. Start the program `/opt/rhcsa/run-proc-02/malachite-job` so that it keeps running in the background with a nice value of **12**. Every running copy of it must have that nice value.

## Hints

### Hint 1

`tuned-adm` has subcommands to show the active profile, to list all profiles, to name the recommended one and to switch. `tuned-adm --help` lists them.

### Hint 2

`tuned-adm recommend` prints one name. `sudo tuned-adm profile <name>` applies it and stores it for the next boot, as long as the `tuned` service is enabled.

### Hint 3

`nice -n <value> <command>` starts a command with a nice value; `&` at the end puts it in the background. `ps -o pid,ni,comm -C malachite-job` shows the result. If a copy with the wrong value is running, end it with `pkill` or change it with `renice`.

## Checks

- The recommended tuned profile is active and tuned starts at boot
- malachite-profile.txt holds the name of the recommended profile
- malachite-job is running with a nice value of 12

## Solution

```bash
tuned-adm active
tuned-adm recommend                      # virtual-guest on the lab VMs
sudo tuned-adm profile "$(tuned-adm recommend)"
tuned-adm recommend > /opt/rhcsa/run-proc-02/malachite-profile.txt
systemctl is-enabled tuned

nice -n 12 /opt/rhcsa/run-proc-02/malachite-job &
ps -o pid,ni,comm -C malachite-job
```

As a transient systemd unit instead of a background job of your shell: `sudo systemd-run --unit=malachite-job -p Nice=12 /opt/rhcsa/run-proc-02/malachite-job`.

Why it works: `tuned-adm recommend` looks at what the machine is (a virtual machine, a laptop, a server) and names the matching profile; `tuned-adm profile` applies it and writes the name to `/etc/tuned/active_profile`, which the `tuned` service reads at every boot. The nice value runs from -20 (highest priority) to 19 (lowest), and a process inherits it from its parent, normally 0. `nice -n 12` starts the program with 12 from the beginning; `renice` is the tool for a process that is already running. Any user may raise the nice value of their own processes; lowering it needs root.

Not verified on a real machine: that `tuned-adm active` prints `Current active profile: <name>` in exactly that form on the RHEL 10 family, that the program shows up under the name `malachite-job` in `ps` (it is a bash script started by path, which normally gives the script name), and the `-p Nice=12` form of `systemd-run`.
