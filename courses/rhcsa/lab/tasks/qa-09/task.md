---
id: qa-09
title: Limited sudo rights for a group on w1
domain: users
competency: usr-sudo
host: w1
minutes: 7
difficulty: 2
kind: build
snapshot: false
---

## Task

On `w1`, the group `thames` exists. The user `tiber` is a member of it; the user `severn` is not.

1. Members of `thames` can run `/usr/bin/systemctl` and `/usr/bin/journalctl`, with any arguments, as root through `sudo`.
2. They are not asked for a password.
3. They can run no other command through `sudo`.
4. Users who are not in `thames` gain nothing.

## Hints

### Hint 1

Put the rule in a file of its own under `/etc/sudoers.d/`, edited with `visudo -f <file>`, which refuses to save a syntax error. A group is written with a leading `%`.

### Hint 2

A rule reads `who  where=(as whom)  commands`. Commands are full paths separated by commas. `man sudoers` has examples under "EXAMPLES"; the tag for no password is `NOPASSWD:`.

### Hint 3

`sudo -l -U tiber` lists what `tiber` may run. `sudo -l -U severn` must say that `severn` is not allowed to run `sudo`.

## Checks

- tiber runs /usr/bin/systemctl as root through sudo without a password
- tiber runs /usr/bin/journalctl as root through sudo without a password
- tiber can run no other command through sudo
- severn, who is not in thames, has no sudo rights

## Solution

```bash
ssh w1
echo '%thames ALL=(root) NOPASSWD: /usr/bin/systemctl, /usr/bin/journalctl' | sudo tee /etc/sudoers.d/thames
sudo chmod 440 /etc/sudoers.d/thames
sudo visudo -c
sudo -l -U tiber
sudo -l -U severn
exit
```

`sudo visudo -f /etc/sudoers.d/thames` is the interactive way and checks the syntax when you save.

Why it works: `sudo` reads `/etc/sudoers` and every file in `/etc/sudoers.d/` whose name has no dot. `%thames` makes the rule apply to the members of the group, `(root)` names the user the commands run as, and the list after `NOPASSWD:` is the complete set of commands: a command given without arguments in the rule may be run with any arguments, and anything that is not listed is refused. The tag `NOPASSWD:` applies to all commands that follow it on the line. A syntax error in these files breaks `sudo` for everyone, so run `visudo -c` before you log out.

Not verified on a real machine: that `sudo -n` succeeds for an account whose password is locked (`tiber` has none) with the PAM configuration of the RHEL 10 family; the first three checks run `sudo -n` as `tiber`.
