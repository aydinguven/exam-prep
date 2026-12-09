---
id: qa-16
title: Time synchronisation with one server
domain: deploy
competency: sys-services
host: cp1
minutes: 7
difficulty: 2
kind: build
snapshot: false
---

## Task

On `cp1`:

1. The system clock is synchronised with the time server `w2` and with no other time server.
2. The time service is running now and starts at boot.

## Hints

### Hint 1

The time service is `chronyd`; its configuration is `/etc/chrony.conf`. `man chrony.conf` describes the directives `server` and `pool`.

### Hint 2

Lines that start with `pool` or `server` name the time sources. Comment out the ones that are there and add one line for `w2`; the option `iburst` makes the first synchronisation faster.

### Hint 3

The file is only read when the service starts. `chronyc sources` lists the sources the running service uses.

## Checks

- w2 is the only time server in the configuration of the time service on cp1
- The time service is running, starts at boot and has w2 as a source

## Solution

```bash
sudo sed -i -E 's/^[[:space:]]*(pool|server)[[:space:]]/#&/' /etc/chrony.conf
echo 'server w2 iburst' | sudo tee -a /etc/chrony.conf
grep -E '^(server|pool)' /etc/chrony.conf
sudo systemctl enable --now chronyd
sudo systemctl restart chronyd          # needed if it was already running
chronyc sources
```

Why it works: `chronyd` reads its sources from `/etc/chrony.conf` when it starts; with every other `pool` and `server` line commented out, `w2` is the only one left. `enable` makes the service start at boot and `--now` starts it for the current boot. `chronyc sources` shows `w2` in its list; the first column tells whether it is reachable and selected, which depends on `w2` answering time requests and is not part of this task.

Not verified on a real machine: that the default `/etc/chrony.conf` of the RHEL 10 family names its sources only with `pool` or `server` lines in that file (the first check also reads `/etc/chrony.d/*.conf` if present), and that `chronyc -n sources` lists a source that does not answer, which the second check relies on.
