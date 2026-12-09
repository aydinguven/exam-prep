---
id: qa-17
title: Default boot target of w1
domain: deploy
competency: sys-services
host: w1
minutes: 4
difficulty: 1
kind: build
snapshot: false
---

## Task

On `w1`, the system boots into the multi-user target (text mode, no graphical interface) by default.

Only the default for the next boot is asked for: no reboot is needed.

## Hints

### Hint 1

`systemctl get-default` prints the target the system boots into.

### Hint 2

`systemctl` has a subcommand that sets the default target. It changes what the next boot does, not the running system.

## Checks

- The default boot target of w1 is multi-user.target

## Solution

```bash
ssh w1
systemctl get-default
sudo systemctl set-default multi-user.target
systemctl get-default
exit
```

Why it works: the default target is the symbolic link `/etc/systemd/system/default.target`; `systemctl set-default` points it at the unit you name, and systemd follows it at the next boot. `systemctl isolate` would change the running system instead and is not asked for here. On a server without a display manager `graphical.target` adds nothing, and `multi-user.target` is the right default.

Not verified on a real machine: that `systemctl set-default graphical.target`, which the setup script runs on `w1`, succeeds on the cloud image and that a machine left with that default still boots normally without a display manager (it should: `graphical.target` pulls in `multi-user.target`).
