---
id: sec-selinux-01
title: Make a web server work on a new port and document root under SELinux
domain: security
competency: sec-selinux
host: cp1
minutes: 15
difficulty: 3
kind: troubleshoot
snapshot: false
docs:
  - label: Using SELinux
    url: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/html/using_selinux/index
---

## Task

A colleague moved the web site on `cp1`: the file `/etc/httpd/conf.d/sequoia.conf` makes `httpd` listen on port **8283** and serve the directory `/srv/sequoia/html`. Since then `httpd` does not start, and the colleague suggests turning SELinux off. Do not.

Make the site work with SELinux **enforcing**:

1. `curl http://localhost:8283/` must return the page `/srv/sequoia/html/index.html`.
2. `httpd` must start at boot.
3. Every fix must survive a reboot and a complete relabel of the file system (`restorecon` must not undo it).
4. The site will later fetch data from other servers: set the SELinux Boolean `httpd_can_network_connect` to on, persistently.

The Apache configuration is correct: do not change `/etc/httpd/conf.d/sequoia.conf`, and do not move the files. SELinux must stay enforcing, now and in `/etc/selinux/config`.

## Hints

### Hint 1

Start with the error: `sudo systemctl status httpd` and `sudo journalctl -u httpd -e` say which step failed. SELinux denials are in the audit log: `sudo ausearch -m AVC -ts recent`, and `sudo journalctl -t setroubleshoot` often proposes the command that fixes it. There are two separate problems; the second only shows after the first is fixed.

### Hint 2

SELinux lets `httpd` bind only to ports of the type `http_port_t` (`sudo semanage port -l | grep http_port_t`) and read only files with a web content type (`ls -Zd /var/www/html` shows the type that works). `man semanage-port` and `man semanage-fcontext` end with examples.

### Hint 3

A type set with `chcon` is lost at the next relabel. The persistent way is a rule plus applying it: `semanage fcontext -a -t <type> '<path>(/.*)?'`, then `restorecon -Rv <path>`. For a Boolean, `setsebool` without `-P` lasts until the reboot only.

## Checks

- SELinux is enforcing now and in /etc/selinux/config
- Port 8283/tcp has the type http_port_t
- The file context rules give /srv/sequoia/html a web content type
- The files in /srv/sequoia/html carry a web content type
- The Boolean httpd_can_network_connect is on now and after a reboot
- /etc/httpd/conf.d/sequoia.conf is unchanged
- httpd is enabled and serves the page on http://localhost:8283/

## Solution

```bash
sudo systemctl status httpd             # failed: cannot bind to port 8283, permission denied
sudo ausearch -m AVC -ts recent         # denied { name_bind } ... src=8283

sudo semanage port -a -t http_port_t -p tcp 8283
sudo systemctl enable --now httpd
curl http://localhost:8283/             # 403 Forbidden: the second problem
ls -Zd /srv/sequoia/html /var/www/html  # var_t against httpd_sys_content_t

sudo semanage fcontext -a -t httpd_sys_content_t '/srv/sequoia(/.*)?'
sudo restorecon -Rv /srv/sequoia
curl http://localhost:8283/

sudo setsebool -P httpd_can_network_connect on
getsebool httpd_can_network_connect
getenforce
```

Why it works: under SELinux the `httpd` process runs in the domain `httpd_t`, and the policy says which port types it may bind and which file types it may read. Port 8283 had no web type and `/srv/sequoia` had the generic type `var_t`, so both were refused although the ordinary permissions were fine. `semanage port -a` adds the port to `http_port_t`. `semanage fcontext -a` stores a rule in the local policy (see it with `semanage fcontext -l -C`), and `restorecon` applies the rules to the files; because the rule is stored, a relabel gives the same result, which `chcon` cannot promise. `setsebool -P` writes the Boolean into the policy store so that it is on after a reboot as well.

Not verified on a real machine: that port 8283 has no type of its own in the the RHEL 10 family policy (if `semanage port -a` answers "already defined", use `-m` instead of `-a`), and that `httpd` answers 403 instead of refusing to start while the document root is unreadable. The check uses `matchpathcon -n <path>` (from `libselinux-utils`) to ask which type the rules give a path, and reads the persistent Boolean value from the second column of `semanage boolean -l`; neither output format was confirmed on RHEL 10.
