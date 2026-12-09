---
id: qa-01
title: Host name and name resolution on w1
domain: networking
competency: nw-ip
host: w1
minutes: 8
difficulty: 2
kind: build
snapshot: false
---

## Task

On `w1`:

1. The static host name is `w1.elbe.example`.
2. The name `elbe-archive.elbe.example` resolves to `192.0.2.45`.
3. The network connection that `w1` uses has the DNS search domain `elbe.example`.

All three must persist after a reboot.

Do not change the address, prefix or gateway of `w1`: you would lose the connection.

## Hints

### Hint 1

`hostnamectl` shows and sets the host name. The static name is the one stored on disk and used at boot.

### Hint 2

A name that no DNS server knows is resolved from a local file that lists an address followed by names. `getent hosts <name>` tests the result.

### Hint 3

`nmcli connection show --active` names the connection and its device. The search domain is the property `ipv4.dns-search` of the connection. A changed property only takes effect when it is applied to the device: `nmcli device reapply <device>`.

## Checks

- The static host name of w1 is w1.elbe.example
- elbe-archive.elbe.example resolves to 192.0.2.45 on w1
- The connection that w1 uses has the DNS search domain elbe.example and its address settings are unchanged
- elbe.example is in the search list that w1 uses now

## Solution

```bash
ssh w1
sudo hostnamectl set-hostname w1.elbe.example
hostnamectl

echo '192.0.2.45 elbe-archive.elbe.example' | sudo tee -a /etc/hosts
getent hosts elbe-archive.elbe.example

nmcli -t -f NAME,DEVICE connection show --active     # for example "cloud-init eth0:eth0"
sudo nmcli connection modify "cloud-init eth0" +ipv4.dns-search elbe.example
sudo nmcli device reapply eth0
cat /etc/resolv.conf
exit
```

Why it works: `hostnamectl set-hostname` writes the name to `/etc/hostname`, which is read at every boot, and sets it in the running kernel. The short name stays `w1`, so nothing that uses `w1` breaks. `/etc/hosts` is consulted before DNS because `files` comes first on the `hosts` line of `/etc/nsswitch.conf`. NetworkManager keeps the search domain in the connection profile under `/etc/NetworkManager/system-connections/` and writes it to the `search` line of `/etc/resolv.conf` when the profile is applied; `device reapply` applies it without taking the interface down. Only the DNS part of the profile was touched: method, address and gateway are as before.

Not verified on a real machine: that `nmcli device reapply` rewrites `/etc/resolv.conf` for a changed `ipv4.dns-search` on the NetworkManager of the RHEL 10 family (`sudo nmcli connection up "<name>"` does the same with a short interruption); that cloud-init leaves `/etc/hostname` and `/etc/hosts` alone at the next boot of the cloud image (it does unless `preserve_hostname: false` together with a changed instance, or `manage_etc_hosts: true`, is configured); the name of the connection on the lab VMs, which the scripts find through the device of the default route; and that `nmcli device reapply`, which the reset script runs on `w1` when it removes the search domain, leaves SSH sessions to `w1` that are open at that moment alone.
