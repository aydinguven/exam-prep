---
id: nw-ip-02
title: Set a fully qualified host name, a search domain and an extra DNS server
domain: networking
competency: nw-ip
host: w1
minutes: 10
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Configuring and managing networking
    url: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/html/configuring_and_managing_networking/index
---

## Task

Work on `w1` (`ssh w1` from `cp1`). The machine joins the domain `lapis.test`.

1. The host name of `w1` must be `w1.lapis.test`, also after a reboot. The short host name stays `w1`.
2. Names without a domain must be looked up in the DNS search domain `lapis.test`, now and after a reboot.
3. `149.112.112.112` must be used as an **additional** DNS server, now and after a reboot. The DNS servers in use today stay in use.
4. The names `moonstone.lapis.test` and `moonstone` must resolve to `10.88.44.20` on `w1`, without a DNS server.

Important: you are logged in over the network connection you are changing. Make the changes for points 2 and 3 on the connection that is already active on the interface with the default route; do not create a new connection. Its IPv4 address, its gateway and the way it gets its address must stay exactly as they are. Leave the lines for `cp1`, `w1` and `w2` in `/etc/hosts` alone.

## Hints

### Hint 1

The host name is set with `hostnamectl`. DNS servers and search domains belong to the NetworkManager connection, not to `/etc/resolv.conf`: that file is written by NetworkManager and your edits there would be lost.

### Hint 2

`nmcli connection show --active` names the connection. The properties are `ipv4.dns` and `ipv4.dns-search`; a `+` in front of a property adds a value to what is there instead of replacing it. `man nm-settings-nmcli` lists them.

### Hint 3

`modify` changes the stored profile only. `sudo nmcli device reapply <device>` (or `sudo nmcli connection up <name>`) applies it; then `cat /etc/resolv.conf` shows the `search` and `nameserver` lines. A fixed name goes into `/etc/hosts`: address, full name, short name.

## Checks

- The static host name of w1 is w1.lapis.test and the short name is still w1
- The connection holds the search domain lapis.test and it is active in /etc/resolv.conf
- The connection holds the DNS server 149.112.112.112 and it is active in /etc/resolv.conf
- The IPv4 address, the default gateway and the address method of the connection are unchanged
- moonstone.lapis.test and moonstone resolve to 10.88.44.20 through /etc/hosts
- The entries for cp1, w1 and w2 in /etc/hosts are unchanged

## Solution

```bash
ssh w1
sudo hostnamectl set-hostname w1.lapis.test
hostnamectl --static; hostname -s

nmcli connection show --active          # the name of the connection, for example "cloud-init eth0"
ip route show default                   # ... dev eth0: the device
sudo nmcli connection modify "cloud-init eth0" +ipv4.dns 149.112.112.112 +ipv4.dns-search lapis.test
sudo nmcli device reapply eth0
cat /etc/resolv.conf

echo '10.88.44.20 moonstone.lapis.test moonstone' | sudo tee -a /etc/hosts
getent hosts moonstone
```

Why it works: `hostnamectl set-hostname` writes the static host name to `/etc/hostname`, which is read at boot, and sets it in the running kernel. The short name is everything before the first dot, so `hostname -s` still prints `w1` and other machines that call this one `w1` notice nothing. `+ipv4.dns` and `+ipv4.dns-search` append to the lists in the connection profile; the address, the gateway and `ipv4.method` are other properties and are not touched. When the address comes from DHCP, the servers from the profile are used together with the ones the DHCP server announces. NetworkManager writes the result to `/etc/resolv.conf`: a `search` line (a name without a dot is tried with that domain added) and one `nameserver` line per server. `/etc/hosts` is asked before DNS, so `moonstone` resolves without any server.

Not verified on a real machine: that `nmcli device reapply` applies DNS changes without interrupting the ssh session (`sudo nmcli connection up "<name>"` is the alternative and can pause the session for a second); that NetworkManager writes `/etc/resolv.conf` directly on the cloud image (no `systemd-resolved` in between); and that cloud-init does not set the host name back to `w1` or rewrite `/etc/hosts` at the next boot. `149.112.112.112` is a public resolver (Quad9), chosen because a server that does not answer would slow down every lookup on `w1`.
