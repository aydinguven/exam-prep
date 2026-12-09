---
id: nw-firewall-01
title: Open a service and a port and reject one network with firewalld
domain: networking
competency: nw-firewall
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Configuring firewalls and packet filters
    url: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/html/configuring_firewalls_and_packet_filters/index
---

## Task

A mail gateway will be installed on `cp1`. Prepare the firewall, in the default zone:

1. Allow the service `imaps`.
2. Allow the port `5180/tcp`.
3. **Reject** (answer with an error, not silently drop) all IPv4 traffic that comes from the network `10.77.31.0/24`.

All three must be in effect now and must still be there after a reboot or a firewall reload.

Do not remove anything that is allowed today. In particular the `ssh` service must stay allowed: you are logged in through it.

## Hints

### Hint 1

`sudo firewall-cmd --list-all` shows the default zone as it runs now; with `--permanent` it shows what is stored on disk. They are two separate configurations.

### Hint 2

`--add-service=` and `--add-port=` change the running firewall only. Either give each command twice, once with `--permanent`, or make the permanent change and then `sudo firewall-cmd --reload`. Another way round: change the runtime and save it with `--runtime-to-permanent`.

### Hint 3

A condition on the source address needs a rich rule: `--add-rich-rule='rule family="ipv4" source address="<network>" reject'`. `man firewalld.richlanguage` has the syntax and examples.

## Checks

- Service imaps is allowed at runtime and permanently
- Port 5180/tcp is open at runtime and permanently
- Traffic from 10.77.31.0/24 is rejected at runtime and permanently
- The ssh service is still allowed at runtime and permanently
- firewalld is enabled and running

## Solution

```bash
sudo firewall-cmd --list-all
sudo firewall-cmd --permanent --add-service=imaps
sudo firewall-cmd --permanent --add-port=5180/tcp
sudo firewall-cmd --permanent --add-rich-rule='rule family="ipv4" source address="10.77.31.0/24" reject'
sudo firewall-cmd --reload
sudo firewall-cmd --list-all
```

Why it works: firewalld keeps a runtime configuration (what the kernel filters with now) and a permanent one (files under `/etc/firewalld`, loaded at start). `--permanent` writes the second, and `--reload` replaces the runtime with it, so after the reload both agree. Services and ports only say what is allowed for everybody; a rule that depends on who is asking needs the rich language. A rich rule with `reject` is evaluated before the allowed services of the zone, so hosts in `10.77.31.0/24` are refused even on `imaps`. Binding the network to the `block` zone with `--zone=block --add-source=10.77.31.0/24` has the same effect, and the check accepts it too.
