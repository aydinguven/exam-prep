---
id: qa-20
title: SELinux file context, port label and Boolean
domain: security
competency: sec-selinux
host: cp1
minutes: 10
difficulty: 2
kind: build
snapshot: false
---

## Task

On `cp1`, a web server will later serve the directory `/srv/orinoco` on TCP port `8303`, with part of its content on an NFS share. No web server has to be installed.

1. The directory `/srv/orinoco` and everything in it, including files created later, has the SELinux type `httpd_sys_content_t`. This survives a relabel of the file system.
2. TCP port `8303` has the SELinux port type `http_port_t`.
3. The SELinux Boolean `httpd_use_nfs` is on, now and after a reboot.

SELinux stays in enforcing mode.

## Hints

### Hint 1

`chcon` changes a label until the next relabel only. The lasting way is a rule in the policy, added with `semanage fcontext`, followed by `restorecon` to apply it. `man semanage-fcontext` ends with the exact example.

### Hint 2

`semanage port -l | grep http` lists the port types. `semanage port -a` adds a port to a type; it needs the type, the protocol and the number.

### Hint 3

`getsebool -a | grep httpd` lists the Booleans. `setsebool` without `-P` changes the running value only.

## Checks

- The policy has a local rule that labels /srv/orinoco and its content httpd_sys_content_t
- /srv/orinoco and /srv/orinoco/index.html carry the type httpd_sys_content_t
- TCP port 8303 has the port type http_port_t
- Boolean httpd_use_nfs is on now and after a reboot, and SELinux is enforcing

## Solution

```bash
sudo semanage fcontext -a -t httpd_sys_content_t '/srv/orinoco(/.*)?'
sudo restorecon -Rv /srv/orinoco
ls -Zd /srv/orinoco /srv/orinoco/index.html

sudo semanage port -a -t http_port_t -p tcp 8303
sudo semanage port -l | grep '^http_port_t'

sudo setsebool -P httpd_use_nfs on
sudo semanage boolean -l | grep '^httpd_use_nfs'
getenforce
```

Why it works: the policy holds a list of path patterns and the label each one should have. `semanage fcontext -a` adds a pattern to the local part of that list (`(/.*)?` means the directory itself and everything below it), and `restorecon` sets the labels on disk from the list, so they are set again after any relabel and new files inherit the type of the directory. `semanage port -a` adds the number to the ports that programs of the `httpd_t` domain may bind to. `setsebool -P` writes the value to the policy store as well as to the running kernel; without `-P` it is lost at reboot.

Not verified on a real machine: that TCP port 8303 has no port type of its own in the RHEL 10 targeted policy (if it had one, `semanage port -a` would fail and `semanage port -m` would be the command), and the exact column layout of `semanage boolean -l`, which the last check reads as `httpd_use_nfs (on , on)`.
