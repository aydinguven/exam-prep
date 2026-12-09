---
id: usr-sudo-01
title: Grant sudo rights to a group and to one user with a drop-in file
domain: users
competency: usr-sudo
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: true
---

## Task

On `cp1` the group `andromeda` (with the member `spica`) and the user `regulus` exist. Give them privileges with **one new file**, `/etc/sudoers.d/andromeda`. Do not edit `/etc/sudoers` itself.

1. Every member of the group `andromeda` may run **any command as any user** through `sudo` **without** being asked for a password.
2. The user `regulus` may run exactly these two commands as `root`, and is asked for a password as usual:
   - `/usr/bin/systemctl restart chronyd`
   - `/usr/bin/journalctl` (with any arguments)
3. The file belongs to `root`, has mode `0440`, and the whole sudo configuration passes a syntax check.

Keep your current terminal open until the checks pass: a syntax error in a sudo file is easiest to repair from a shell that is already root (`sudo -i` before you start).

## Hints

### Hint 1

A sudo rule reads `who where=(as whom) what`. A group is written with a percent sign in front: `%groupname`. `man sudoers` has a long EXAMPLES section near the end.

### Hint 2

`NOPASSWD:` in front of the command list removes the password question. Several commands are separated by commas, with full paths. A command written with arguments allows only those arguments; a command written alone allows any.

### Hint 3

`sudo visudo -f /etc/sudoers.d/andromeda` edits the file, checks the syntax before saving and sets the mode. `sudo visudo -c` checks everything, and `sudo -l -U <user>` shows what a user is allowed to do.

## Checks

- /etc/sudoers.d/andromeda exists, belongs to root and has mode 0440
- visudo -c reports no error in the sudo configuration
- spica, a member of andromeda, may run every command as any user without a password
- regulus may run systemctl restart chronyd and journalctl as root
- regulus is asked for a password and may run nothing else
- /etc/sudoers itself is unchanged

## Solution

```bash
sudo visudo -f /etc/sudoers.d/andromeda
```

Content of the file:

```text
%andromeda ALL=(ALL) NOPASSWD: ALL
regulus ALL=(root) /usr/bin/systemctl restart chronyd, /usr/bin/journalctl
```

```bash
sudo visudo -c
sudo chmod 0440 /etc/sudoers.d/andromeda     # only needed if you did not use visudo
sudo -l -U spica
sudo -l -U regulus
```

Why it works: `/etc/sudoers` ends with a line that includes every file in `/etc/sudoers.d/`, so a drop-in file adds rules without touching the main file, and removing the file removes the rules. In a rule, the first field is the user or `%group`, `ALL=` is the host (always `ALL` on a single machine), the brackets hold the user the command may run as, and the rest is the command list. `NOPASSWD:` applies to the commands that follow it. `systemctl restart chronyd` written out in full allows exactly that command line, so `regulus` cannot restart anything else, while `journalctl` without arguments in the rule allows any arguments. `visudo` refuses to save a file with a syntax error, which matters because sudo skips broken rules and can stop working. sudo also ignores files in `/etc/sudoers.d/` whose names contain a dot or end in `~`, so do not call the file `andromeda.conf`. `sudo -l -U` asks sudo itself what it would allow, which is a better test than reading the file.

Not verified on a real machine: the exact layout of `sudo -l -U` output on sudo 1.9.15 (the checks look for `(ALL) NOPASSWD: ALL` or `(ALL : ALL) NOPASSWD: ALL` for spica and `(root) ... /usr/bin/systemctl restart chronyd` for regulus), and that sudo on the RHEL 10 family keeps working for the lab user when a drop-in has a syntax error (sudo 1.9 skips the broken line; `snapshot` is false on that assumption).
