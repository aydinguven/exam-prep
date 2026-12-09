---
id: nw-ip
title: IPv4 and IPv6 addresses and hostname resolution
domain: networking
competency: nw-ip
order: 1
minutes: 25
---

## The idea

On RHEL 10 the network is managed by **NetworkManager**. It keeps **connection profiles**: named sets of settings (addresses, gateway, DNS servers) that it applies to a **device**, the network interface. The profiles are files, called keyfiles, in `/etc/NetworkManager/system-connections/`. The old `ifcfg` files are gone.

You change profiles with `nmcli`. Commands such as `ip addr add` change only the running system and are lost at the next boot, so use `ip` to look and `nmcli` to configure.

Every change has two steps: **modify** the profile (saved to disk at once), then **activate** it so the device uses the new settings.

**Hostname resolution** is how a name becomes an address. The system asks `/etc/hosts` first and then the DNS servers listed in `/etc/resolv.conf`.

## Look first

```bash
ip -br addr                              # devices and their addresses, one line each
ip route; ip -6 route                    # the default line is the gateway
nmcli device status                      # device, state, connection name
nmcli connection show                    # all profiles
nmcli connection show --active
nmcli -f ipv4,ipv6 connection show "System eth0"    # the settings of one profile
```

A connection name often contains a space (`System eth0`, `Wired connection 1`, `cloud-init eth0`): put it in quotes. Tab completion works for names and for property names.

## Set a static IPv4 and IPv6 address

```bash
sudo nmcli connection modify "System eth0" \
  ipv4.method manual ipv4.addresses 192.0.2.10/24 ipv4.gateway 192.0.2.1 ipv4.dns 192.0.2.53 \
  ipv6.method manual ipv6.addresses 2001:db8:1::10/64 ipv6.gateway 2001:db8:1::1
sudo nmcli connection up "System eth0"   # activate: applies the whole profile
ip -br addr; ip route
```

| Property | Meaning |
|---|---|
| `ipv4.method` | `auto` is DHCP, `manual` is static. `manual` needs an address in the same command. |
| `ipv4.addresses` | Address with prefix: `192.0.2.10/24`. Without a prefix you get `/32`. |
| `ipv4.gateway` | The default gateway |
| `ipv4.dns` | DNS server; several separated by commas |
| `ipv4.dns-search` | Domain added to short names |
| `connection.autoconnect` | `yes`: activate this profile at boot |

The `ipv6.*` properties are the same. For IPv6, `auto` means router advertisements and `dhcp` means DHCPv6.

A `+` adds a value to a list and a `-` removes one. Without a sign the list is replaced:

```bash
sudo nmcli connection modify "System eth0" +ipv4.addresses 10.77.21.10/24    # a second address
sudo nmcli connection modify "System eth0" -ipv4.addresses 10.77.21.10/24    # take it out again
sudo nmcli device reapply eth0           # apply changes without taking the connection down
```

When you work over ssh on the same connection, `+` is what keeps you logged in: `ipv4.addresses 10.77.21.10/24` without it would replace the address you came in on.

To create a profile for a device that has none:

```bash
sudo nmcli connection add type ethernet ifname eth1 con-name lab-eth1 \
  ipv4.method manual ipv4.addresses 192.0.2.20/24
```

`nmtui` does the same in text menus, if you prefer that to remembering property names.

## Hostname

```bash
hostnamectl                              # the current names
sudo hostnamectl hostname web1.example.com    # stored in /etc/hostname, kept after a reboot
```

## Hostname resolution

Without DNS, a line in `/etc/hosts` is enough: address first, then the full name, then short names.

```bash
echo '10.77.21.50 juniper.grove.test juniper' | sudo tee -a /etc/hosts
getent hosts juniper                     # asks the way every program does
```

DNS servers belong in the connection profile, because NetworkManager writes `/etc/resolv.conf` and overwrites edits made by hand:

```bash
sudo nmcli connection modify "System eth0" ipv4.dns "192.0.2.53,192.0.2.54" ipv4.dns-search example.com
sudo nmcli connection modify "System eth0" ipv4.ignore-auto-dns yes   # do not use the DNS servers from DHCP
sudo nmcli connection up "System eth0"
cat /etc/resolv.conf
```

The order "files, then DNS" comes from the `hosts:` line in `/etc/nsswitch.conf`. `getent hosts NAME` follows that order. `dig` and `host` (package `bind-utils`, not always installed) ask DNS only and never see `/etc/hosts`.

## Network services at boot

Three things must be true for the network to come back after a reboot: the `NetworkManager` service is enabled (it is by default), the profile has `connection.autoconnect yes` (the default), and any service the task names is enabled.

```bash
systemctl is-enabled NetworkManager
nmcli -f connection.autoconnect connection show "System eth0"
sudo nmcli connection modify "System eth0" connection.autoconnect yes
sudo systemctl enable --now sshd         # the same pattern for any network service
```

## Exam traps

| Symptom | Cause | Fix |
|---|---|---|
| `ip addr` still shows the old address | Profile modified but not activated | `nmcli connection up NAME` or `nmcli device reapply DEV` |
| Address is gone after reboot | Set with `ip addr add` | Set it with `nmcli connection modify` |
| ssh session hangs after the change | The original address was replaced | Use `+ipv4.addresses` on a connection you are logged in over |
| Address has `/32` | Prefix left out | Write `/24` (or what the task says) |
| Error that `ipv4.addresses` cannot be empty | `ipv4.method manual` set before an address exists | Give both in one command |
| IPv6 address stored but not on the device | `ipv6.method` is `disabled` or `ignore` | Add `ipv6.method manual` |
| `/etc/resolv.conf` edit disappeared | NetworkManager rewrote it | Set `ipv4.dns` in the profile |
| `ping name` works, `dig name` does not | The name is only in `/etc/hosts` | Expected; test with `getent hosts` |
| Two profiles for one device, the wrong one comes up at boot | Both have autoconnect | Delete the extra one or set its `connection.autoconnect no` |

- If you edit a keyfile by hand, run `sudo nmcli connection reload`. The file must belong to root with mode 600 or it is ignored.
- A netmask of 255.255.255.0 is `/24`, 255.255.0.0 is `/16`, 255.255.255.128 is `/25`.

## Find it on the system

- `man nmcli-examples`: complete command lines to adapt. The fastest help on the exam.
- `man nm-settings-nmcli`: every property (`ipv4.*`, `ipv6.*`, `connection.*`) with its allowed values. If that page is missing, check this with `man nm-settings`.
- `man nmcli`, `man hostnamectl`, `man 5 hosts`, `man 5 resolv.conf`, `man 5 nsswitch.conf`
- `sudo ls /etc/NetworkManager/system-connections/` and `sudo cat` on a file there show what a profile looks like on disk.

## Try it

On `cp1`. This uses a dummy device, so the connection you are logged in over is not touched.

```bash
nmcli device status; ip -br addr; ip route
sudo nmcli connection add type dummy ifname try0 con-name try-dummy \
  ipv4.method manual ipv4.addresses 10.99.88.10/24 \
  ipv6.method manual ipv6.addresses fd00:99:88::10/64
ip -br addr show try0
sudo cat /etc/NetworkManager/system-connections/try-dummy.nmconnection
sudo nmcli connection modify try-dummy +ipv4.addresses 10.99.88.11/24
ip -br addr show try0                    # the second address is not there yet
sudo nmcli device reapply try0
ip -br addr show try0                    # now it is
nmcli -f connection.autoconnect,ipv4.addresses connection show try-dummy
sudo nmcli connection delete try-dummy

getent hosts w2; grep '^hosts' /etc/nsswitch.conf; cat /etc/resolv.conf
```

Then do the tasks for this topic.
