---
id: sec-selinux-02
title: Return SELinux to enforcing and read file and process contexts
domain: security
competency: sec-selinux
host: cp1
minutes: 6
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Using SELinux
    url: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/html/using_selinux/index
---

## Task

Somebody relaxed SELinux on `cp1` while searching for a fault and did not put it back.

1. SELinux must be in **enforcing** mode now, without a reboot.
2. SELinux must also be in enforcing mode after every later reboot.
3. Write the SELinux **type** of the file `/etc/shadow` to `/opt/rhcsa/sec-selinux-02/sunstone-file.txt`.
4. Write the SELinux **type** of the running `crond` process to `/opt/rhcsa/sec-selinux-02/sunstone-process.txt`.

Each file holds the type only (the third part of the context, a word ending in `_t`), on one line.

## Hints

### Hint 1

`getenforce` prints the current mode and `sestatus` also shows the mode from the configuration file. The running mode and the mode at boot are set in two different places.

### Hint 2

`sudo setenforce 1` switches the running system. The mode at boot is the line `SELINUX=` in `/etc/selinux/config`; the comments in that file list the allowed values.

### Hint 3

Many commands show SELinux contexts with the option `-Z`: `ls -Z <file>`, `ps -eZ`. A context is `user:role:type:level`.

## Checks

- SELinux is enforcing now
- SELinux is enforcing after a reboot
- sunstone-file.txt holds the SELinux type of /etc/shadow
- sunstone-process.txt holds the SELinux type of the crond process

## Solution

```bash
getenforce; sestatus
sudo setenforce 1
sudo sed -i 's/^SELINUX=.*/SELINUX=enforcing/' /etc/selinux/config
grep '^SELINUX=' /etc/selinux/config

ls -Z /etc/shadow                       # system_u:object_r:shadow_t:s0
echo shadow_t > /opt/rhcsa/sec-selinux-02/sunstone-file.txt
ps -eZ | grep crond                     # system_u:system_r:crond_t:s0-s0:c0.c1023
echo crond_t > /opt/rhcsa/sec-selinux-02/sunstone-process.txt
```

Why it works: `setenforce` changes the mode of the running kernel and is forgotten at the next boot; `/etc/selinux/config` is read at boot and has no effect on the running system. A task that says "now and after a reboot" therefore always needs both. In permissive mode SELinux only logs what it would have denied, which is useful for finding a fault and wrong as a permanent state. Every file and every process carries a context; the type is the part the policy rules are written for: processes of type `crond_t` may do what the policy allows `crond_t`, and only a few types may read files of type `shadow_t`. `-Z` is the common option for seeing contexts in `ls`, `ps`, `id` and `ss`.

Not verified on a real machine: that the types on the RHEL 10 family are `shadow_t` and `crond_t` (the checks compare your answer with what the machine reports at that moment, so read them from the commands and do not copy them from here).
