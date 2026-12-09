---
id: nw-firewall
title: Restrict network access with firewalld
domain: networking
competency: nw-firewall
order: 2
minutes: 20
---

## The idea

A firewall decides which incoming network packets reach the programs on the machine. On RHEL 10 the service is **firewalld** and the command is `firewall-cmd`.

firewalld sorts traffic into **zones**. A zone is a list of what is allowed. Every network interface belongs to one zone, and an interface that was never assigned belongs to the **default zone**, normally `public`. Whatever a zone does not allow is refused.

What you allow is usually a **service**, a name for one or more ports (`http` is 80/tcp, `nfs` is 2049/tcp), or a plain **port** when no service name exists for it.

The one rule that decides most exam points: firewalld has two configurations.

| Configuration | What it is | Changed by |
|---|---|---|
| **Runtime** | What filters packets right now. Lost at reload or reboot. | `firewall-cmd ...` |
| **Permanent** | Files under `/etc/firewalld/`. Loaded at start and at reload. | `firewall-cmd --permanent ...` |

A task almost always wants both: working now and after a reboot.

## Look first

```bash
sudo firewall-cmd --state                 # running
sudo firewall-cmd --get-default-zone      # public
sudo firewall-cmd --get-active-zones      # zones with an interface or source bound to them
sudo firewall-cmd --list-all              # the default zone, runtime
sudo firewall-cmd --list-all --permanent  # the default zone, permanent
sudo firewall-cmd --list-all --zone=block
sudo firewall-cmd --get-services | tr ' ' '\n' | grep -i nfs    # find a service name
sudo firewall-cmd --info-service=imaps    # which ports a service means
```

## Allow a service or a port

The pattern to use every time: write the permanent configuration, then reload so the runtime matches it.

```bash
sudo firewall-cmd --permanent --add-service=https
sudo firewall-cmd --permanent --add-port=5180/tcp
sudo firewall-cmd --permanent --add-port=6000-6010/udp
sudo firewall-cmd --reload
sudo firewall-cmd --list-all
```

The other way round also works: change the runtime, test, then save everything with `sudo firewall-cmd --runtime-to-permanent`.

To take something away, use `--remove-service=` or `--remove-port=` in the same way. A port always needs its protocol: `5180/tcp`, not `5180`.

Without `--zone=NAME` a command works on the default zone. Add `--zone=NAME` to work on another one.

## Restrict by source

"Only this network" or "not that network" cannot be said with a service alone. There are two tools.

**Rich rules** are full sentences inside a zone:

```bash
# refuse everything from one network
sudo firewall-cmd --permanent --add-rich-rule='rule family="ipv4" source address="10.77.31.0/24" reject'
# allow one service only from one network
sudo firewall-cmd --permanent --add-rich-rule='rule family="ipv4" source address="192.0.2.0/24" service name="mysql" accept'
# allow one port from one host
sudo firewall-cmd --permanent --add-rich-rule='rule family="ipv4" source address="192.0.2.7" port port="8080" protocol="tcp" accept'
sudo firewall-cmd --reload
sudo firewall-cmd --list-rich-rules
```

`reject` answers with an error, so the client fails at once. `drop` stays silent, so the client waits for a timeout. `accept` lets the packet in. A rich rule that rejects or drops is checked before the services of the zone, so it wins over `--add-service`.

If "allow only from that network" is asked, the service must not also be open to everybody: remove it from the zone (`--remove-service=mysql`) and keep the rich rule.

**Source binding** sends all traffic from a network to another zone:

```bash
sudo firewall-cmd --permanent --zone=block --add-source=10.77.31.0/24     # block: rejects everything
sudo firewall-cmd --permanent --zone=trusted --add-source=192.0.2.0/24    # trusted: accepts everything
sudo firewall-cmd --reload
```

| Zone | Behaviour |
|---|---|
| `public` | The usual default: only what is listed is allowed |
| `trusted` | Everything is accepted |
| `block` | Everything is rejected with an error |
| `drop` | Everything is dropped silently |

## Zones and interfaces

```bash
sudo firewall-cmd --set-default-zone=public                         # permanent and runtime at once
sudo firewall-cmd --permanent --zone=internal --change-interface=eth1
sudo firewall-cmd --reload
```

`--set-default-zone` is the exception to the two-step pattern: it needs no `--permanent`.

## The service itself

```bash
sudo systemctl enable --now firewalld
systemctl is-enabled firewalld; systemctl is-active firewalld
```

A firewall that is not running allows everything, and one that is not enabled is gone after a reboot.

## Exam traps

| Symptom | Cause | Fix |
|---|---|---|
| Rule is gone after `--reload` or reboot | Added without `--permanent` | Add it with `--permanent`, then `--reload` |
| Rule is in `--list-all --permanent` but does not work | No `--reload` after `--permanent` | `sudo firewall-cmd --reload` |
| "INVALID_PORT" or "bad port" | Protocol missing | `--add-port=5180/tcp` |
| "INVALID_SERVICE" | No such service name | `--get-services`, or use the port |
| Rich rule is refused | Quoting: single quotes outside, double quotes around values | Copy the form from the man page |
| Service still reachable from everywhere | It is allowed in the zone as well as in the rich rule | `--remove-service`, keep the rule |
| Rule added, client still blocked | Added to another zone than the interface is in | `--get-active-zones`, then use that `--zone` |
| Service is open in the firewall but nothing answers | The program is not running or listens elsewhere | `ss -tlnp`, `systemctl status` |

- Never remove `ssh` from the zone you are logged in through. Read a `--remove-service` line twice before Enter.
- A port open in the firewall is not enough for a service on a non-standard port: SELinux must allow the port too (see the SELinux lesson).
- `firewall-cmd --list-all` shows the runtime. To check what survives a reboot, add `--permanent`.

## Find it on the system

- `man firewall-cmd`: every option; search for "--add-rich-rule" or "--add-source".
- `man firewalld.richlanguage`: the rule syntax and an EXAMPLES section to copy from.
- `man firewalld.zones` describes the predefined zones; `man firewalld.service` the service files.
- Service definitions are XML files in `/usr/lib/firewalld/services/`. Your permanent changes are in `/etc/firewalld/zones/`.
- `firewall-cmd --help | grep rich` is quicker than the man page for option names.

## Try it

On `cp1`. Everything here is runtime only, so the last command puts the firewall back as it was.

```bash
sudo firewall-cmd --get-default-zone; sudo firewall-cmd --get-active-zones
sudo firewall-cmd --list-all
sudo firewall-cmd --info-service=ssh
sudo firewall-cmd --add-port=5999/tcp
sudo firewall-cmd --add-rich-rule='rule family="ipv4" source address="10.99.88.0/24" reject'
sudo firewall-cmd --list-all                  # runtime: both are there
sudo firewall-cmd --list-all --permanent      # permanent: neither is there
sudo cat /etc/firewalld/zones/public.xml      # the file behind the permanent zone, if it exists
sudo firewall-cmd --reload                    # runtime is replaced by permanent
sudo firewall-cmd --list-all
```

Then do the tasks for this topic.
