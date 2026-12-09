---
id: sec-selinux
title: SELinux modes, contexts, port labels and Booleans
domain: security
competency: sec-selinux
order: 2
minutes: 30
---

## The idea

Ordinary permissions ask "may this user open this file?". **SELinux** asks a second question on top: "may this kind of program touch this kind of object?". Both must say yes.

SELinux puts a label, the **context**, on every process, file and network port. A context looks like `system_u:object_r:httpd_sys_content_t:s0`. Only the third part, the **type** (it ends in `_t`), matters on the exam. The **policy** is a long list of rules such as "a process of type `httpd_t` may read files of type `httpd_sys_content_t` and may listen on ports of type `http_port_t`". Everything not listed is denied.

So when a service fails although its configuration and permissions are right, one of three things is usually wrong: a **file label**, a **port label**, or a **Boolean** (an on/off switch for an optional part of the policy). Each has one command to fix it for good. Turning SELinux off is never the answer.

## Modes

```bash
getenforce                     # Enforcing, Permissive or Disabled
sestatus                       # mode now, mode from the config file, policy name
sudo setenforce 0              # permissive now: denials are logged, not enforced
sudo setenforce 1              # enforcing now
```

`setenforce` lasts until the next boot. The mode at boot is in `/etc/selinux/config`:

```text
SELINUX=enforcing
```

Allowed values are `enforcing`, `permissive` and `disabled`. Change the word with an editor; the file is read at boot. Permissive is a diagnosis tool: if the problem disappears with `setenforce 0`, SELinux is the cause. Set it back with `setenforce 1`.

## See contexts

The option is `-Z` almost everywhere:

```bash
ls -Z /var/www/html            # files
ls -Zd /srv/site               # a directory itself
ps -Z -C sshd                  # processes of one program (ps -eZ: all)
id -Z                          # your own shell
```

## File contexts

The policy holds rules that say which path gets which type. `restorecon` sets files back to what the rules say.

```bash
sudo restorecon -Rv /var/www/html              # reset a tree; -v shows what changed
sudo semanage fcontext -l | grep '/var/www'    # look up existing rules
```

Files in a place the policy does not know (a web site under `/srv`, for example) need a rule of your own first, and then `restorecon` to apply it:

```bash
sudo semanage fcontext -a -t httpd_sys_content_t '/srv/site(/.*)?'
sudo restorecon -Rv /srv/site
sudo semanage fcontext -l -C                   # only the local rules you added
```

`'/srv/site(/.*)?'` is a regular expression that means the directory and everything under it. Find the right type by looking at a place that works: `ls -Zd /var/www/html`.

`chcon -t TYPE file` changes a label directly, but stores no rule, so the next `restorecon` or relabel undoes it. Use `semanage fcontext` plus `restorecon` on the exam.

Why labels go wrong: `mv` keeps the old label of a file, while `cp` gives the copy the label of the destination. A file moved from a home directory into `/var/www/html` keeps `user_home_t` and cannot be served until `restorecon` runs.

## Port labels

A service may only listen on ports whose type the policy allows for it.

```bash
sudo semanage port -l | grep http              # http_port_t  tcp  80, 81, 443, ...
sudo semanage port -a -t http_port_t -p tcp 8283      # add port 8283 to that type
sudo semanage port -l -C                       # local changes only
sudo semanage port -d -t http_port_t -p tcp 8283      # remove it again
```

If `-a` answers that the port is already defined, it belongs to another type in the policy: use `-m` (modify) instead of `-a`. Port changes are stored at once and survive a reboot. Restart the service afterwards.

## Booleans

```bash
getsebool -a | grep httpd                      # all Booleans for a subject, with on/off
sudo semanage boolean -l | grep httpd_can      # the same with a one-line description
sudo setsebool -P httpd_can_network_connect on # -P: stored, survives a reboot
getsebool httpd_can_network_connect
```

Without `-P` the change is lost at the next boot. This is the most common lost point in SELinux tasks.

## Find the cause

```bash
sudo ausearch -m AVC -ts recent                # denials of the last 10 minutes
sudo journalctl -t setroubleshoot --since -10m # plain-language explanations with a suggested command
```

Read three things in an AVC line: what was denied (`{ name_bind }`, `{ read }`), the process type (`scontext=...:httpd_t`) and the target type (`tcontext=...:var_t`).

| Denial shows | Likely cause | Fix |
|---|---|---|
| `name_bind` and a port number | Port has no fitting type | `semanage port -a -t ..._port_t -p tcp N` |
| `read`, `open`, `getattr` on a file with type `var_t`, `default_t` or `user_home_t` | Wrong file label | `semanage fcontext -a ...`, then `restorecon -Rv` |
| `name_connect`, or access to NFS or home directories | A Boolean is off | `getsebool -a \| grep NAME`, then `setsebool -P ... on` |

## Exam traps

| Symptom | Cause | Fix |
|---|---|---|
| Works until reboot | `setsebool` without `-P`, or `setenforce` without the config file | `setsebool -P`; edit `/etc/selinux/config` |
| Label is back to wrong after `restorecon` | Fixed with `chcon` only | Add the rule with `semanage fcontext -a` |
| Rule added, `restorecon` changes nothing | Pattern not quoted or mistyped, for example a trailing slash | `semanage fcontext -l -C`, delete with `-d`, add again |
| Task done, system left permissive | `setenforce 0` used for testing | `setenforce 1`, check `getenforce` |

- The config file line is `SELINUX=`, not `SELINUXTYPE=`. A typo in this file can stop the boot.
- Do not set `SELINUX=disabled` unless a task says so in those words. Not verified on a real machine: on RHEL 10 that setting may leave SELinux loaded without a policy instead of switching it off, the full switch being the kernel argument `selinux=0`; check this with `man selinux` and the comments in `/etc/selinux/config`.

## Find it on the system

- `man semanage-fcontext`, `man semanage-port`, `man semanage-boolean`: each has an EXAMPLES section with the exact command form. Worth more than memorising.
- `man restorecon`, `man setsebool`, `man getenforce`, `man ausearch`
- Per-service pages such as `man httpd_selinux` list the types and Booleans of one service, but they come from an extra package and may not be installed; check this with `man -k _selinux`. `semanage boolean -l` and `semanage fcontext -l` give the same facts.

## Try it

On `cp1`. Every change is undone by the last lines.

```bash
getenforce; sestatus | head -5; grep '^SELINUX=' /etc/selinux/config
id -Z; ps -Z -C sshd; ls -Zd /etc /tmp /home /var/www 2>/dev/null
sudo semanage port -l | grep -E '^(ssh|http)_port_t'
sudo semanage boolean -l | grep nfs_home

sudo mkdir -p /srv/try-selinux && sudo touch /srv/try-selinux/index.html
ls -Z /srv/try-selinux                         # var_t
sudo semanage fcontext -a -t httpd_sys_content_t '/srv/try-selinux(/.*)?'
sudo restorecon -Rv /srv/try-selinux           # relabeled to httpd_sys_content_t
sudo semanage fcontext -l -C

sudo semanage fcontext -d '/srv/try-selinux(/.*)?'
sudo rm -r /srv/try-selinux
sudo setenforce 0; getenforce; sudo setenforce 1; getenforce
```

Then do the tasks for this topic.
