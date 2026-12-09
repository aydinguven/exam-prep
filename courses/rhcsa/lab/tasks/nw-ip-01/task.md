---
id: nw-ip-01
title: Add a second IPv4 address, an IPv6 address and a host name entry
domain: networking
competency: nw-ip
host: cp1
minutes: 12
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Configuring and managing networking
    url: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/html/configuring_and_managing_networking/index
---

## Task

`cp1` joins a test network. Work on the NetworkManager connection that is already active on the network interface with the default route (see `nmcli connection show --active` and `ip route`). Do not create a new connection.

1. Add the **additional** IPv4 address `10.77.21.10/24` to that connection.
2. Add the IPv6 address `fd00:77:21::10/64` to that connection.
3. Both addresses must be active now and must still be there after a reboot.
4. The names `juniper.grove.test` and `juniper` must resolve to `10.77.21.50` on `cp1`, without a DNS server.

Important: you are logged in over this connection. The existing IPv4 address, the default gateway and the DNS servers must stay exactly as they are; add, never replace. Do not change the system host name, and leave the lines for `cp1`, `w1` and `w2` in `/etc/hosts` alone.

## Hints

### Hint 1

`nmcli connection modify <name> <property> <value>` replaces a value. With a `+` in front of the property it adds one: `+ipv4.addresses`. `man nmcli-examples` and `man nm-settings-nmcli` are on the system.

### Hint 2

`modify` only changes the stored profile. The running interface takes the change when you activate the profile again with `nmcli connection up <name>`, or with `nmcli device reapply <device>`. Check with `ip addr`.

### Hint 3

Name resolution without DNS is `/etc/hosts`: one line with the address, then the full name, then short names. Test with `getent hosts juniper`.

## Checks

- The connection holds 10.77.21.10/24 and the address is active
- The connection holds fd00:77:21::10/64 and the address is active
- The original IPv4 address, default gateway and DNS servers are unchanged
- juniper.grove.test and juniper resolve to 10.77.21.50 through /etc/hosts
- The system host name and the entries for cp1, w1 and w2 are unchanged

## Solution

```bash
nmcli connection show --active          # the name of the connection, for example "cloud-init eth0"
ip route show default                   # ... dev eth0: the device
nmcli -f ipv4.method,ipv4.addresses,ipv6.method,ipv6.addresses connection show "cloud-init eth0"

sudo nmcli connection modify "cloud-init eth0" +ipv4.addresses 10.77.21.10/24 +ipv6.addresses fd00:77:21::10/64
sudo nmcli device reapply eth0
ip addr show eth0

echo '10.77.21.50 juniper.grove.test juniper' | sudo tee -a /etc/hosts
getent hosts juniper
```

If `ipv6.method` is `disabled` or `ignore`, the IPv6 address is stored but not applied. In that case add `ipv6.method manual` to the `modify` command.

Why it works: a connection profile can hold any number of addresses per family. `+ipv4.addresses` appends to the list, so the first address, the gateway and the DNS servers stay as they were; this also works when the first address comes from DHCP (`ipv4.method auto`), because static addresses are then added to the leased one. The profile is a keyfile in `/etc/NetworkManager/system-connections/`, which is why the addresses return at boot. `/etc/hosts` is asked before DNS (the `files` entry on the `hosts` line of `/etc/nsswitch.conf`), and `getent hosts` uses the same lookup as every program.

Not verified on a real machine: that the profile of the cloud image is stored under `/etc/NetworkManager/system-connections/` and is not rewritten by cloud-init at the next boot; and that `nmcli device reapply` adds the addresses without interrupting the ssh session (`sudo nmcli connection up "<name>"` is the alternative and can pause the session for a second).
