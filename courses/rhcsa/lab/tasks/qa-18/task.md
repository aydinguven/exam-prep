---
id: qa-18
title: A service and a port in the firewall of w1
domain: networking
competency: nw-firewall
host: w1
minutes: 6
difficulty: 1
kind: build
snapshot: false
---

## Task

On `w1`, in the `public` zone of the firewall:

1. The service `amqp` is allowed.
2. TCP port `7433` is open.

Both are in effect now and after a reboot. Everything that was allowed before is still allowed.

## Hints

### Hint 1

`sudo firewall-cmd --list-all` shows what the default zone allows at this moment. `--add-service=` and `--add-port=<number>/<protocol>` add to it.

### Hint 2

`firewalld` has two configurations: the running one and the permanent one. A command with `--permanent` changes only the stored one; `--reload` loads the stored one. Compare `firewall-cmd --list-all` with `firewall-cmd --permanent --list-all` when done.

## Checks

- Service amqp is allowed in the public zone on w1 now
- Service amqp is allowed in the permanent configuration
- Port 7433/tcp is open in the public zone on w1 now
- Port 7433/tcp is open in the permanent configuration
- The ssh service is still allowed on w1

## Solution

```bash
ssh w1
sudo firewall-cmd --permanent --zone=public --add-service=amqp
sudo firewall-cmd --permanent --zone=public --add-port=7433/tcp
sudo firewall-cmd --reload
sudo firewall-cmd --zone=public --list-all
exit
```

Why it works: `--permanent` writes the rule to the zone file under `/etc/firewalld/zones/`, which is what is read at boot, and `--reload` replaces the running rules with the stored ones, so both configurations agree. Adding without `--permanent` would work until the next reload or reboot only. A service is a named set of ports (`firewall-cmd --info-service=amqp` shows 5672/tcp); a port that has no service definition is opened by number and protocol.
