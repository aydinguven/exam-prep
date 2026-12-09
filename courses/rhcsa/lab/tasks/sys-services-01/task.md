---
id: sys-services-01
title: Set the time source and control which services start at boot
domain: deploy
competency: sys-services
host: cp1
minutes: 10
difficulty: 2
kind: build
snapshot: false
---

## Task

Work on `cp1`.

Time service:

1. `cp1` must take its time from the server `w2` and from nothing else. `/etc/chrony.conf` must contain one `server` line for `w2` with the `iburst` option, and no other active `server`, `pool` or `peer` line.
2. `chronyd` must be running with that configuration and start at boot.

Services (three small lab services exist for this task):

3. `spruce-cache.service` must be running now and start at boot.
4. `spruce-relay.service` must be stopped now and must not start at boot. An administrator must still be able to start it by hand.
5. `spruce-agent.service` must be stopped now and must be impossible to start, by hand or at boot, until an administrator reverses your change.

It does not matter whether `w2` really answers time requests.

## Hints

### Hint 1

`/etc/chrony.conf` lists the time sources at the top, usually as a `pool` line. Comment it out and write your own `server` line; `man chrony.conf` explains `server` and `iburst`. The file is read when the service starts.

### Hint 2

`chronyc sources` shows the sources the running service uses. If the old ones are still there, the service has not been restarted.

### Hint 3

Three different levels: `systemctl enable --now` (start now and at boot), `systemctl disable --now` (stop now, do not start at boot, still startable), `systemctl mask` (the unit points to `/dev/null` and cannot be started at all). `mask` does not stop a running service.

## Checks

- /etc/chrony.conf has a server line for w2 with iburst
- No other server, pool or peer line is active in /etc/chrony.conf
- chronyd is enabled, running and uses w2 as its source
- spruce-cache.service is enabled and running
- spruce-relay.service is stopped and disabled
- spruce-agent.service is stopped and masked

## Solution

```bash
sudo vim /etc/chrony.conf
```

Put a `#` in front of every `pool` and `server` line and add:

```text
server w2 iburst
```

```bash
sudo systemctl restart chronyd
sudo systemctl enable chronyd
chronyc sources                         # one line, for w2

sudo systemctl enable --now spruce-cache.service
sudo systemctl disable --now spruce-relay.service
sudo systemctl stop spruce-agent.service
sudo systemctl mask spruce-agent.service
systemctl is-enabled spruce-cache spruce-relay spruce-agent
```

Why it works: `chronyd` reads `/etc/chrony.conf` at start, so the new source only counts after a restart; `iburst` sends a quick burst of requests at start so the clock is set within seconds instead of minutes. `enable` and `disable` create or remove the link that makes a unit part of the boot, and `--now` adds a start or stop. `mask` links the unit name to `/dev/null` in `/etc/systemd/system`, which blocks every way of starting it, including being pulled in by another unit; `unmask` reverses it.

Not verified on a real machine: that `chronyc -n sources` lists a configured server by address while it does not answer (the check looks for the address of `w2` there).
