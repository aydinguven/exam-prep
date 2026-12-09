---
id: usr-sudo
title: Privileged access with sudo
domain: users
competency: usr-sudo
order: 2
minutes: 20
---

## The idea

`root` can do everything, so nobody should work as `root` all day or share its password. `sudo` lets a named user run a command as `root` (or as another user) after typing **their own** password, and writes every use to the log. Who may run what is decided by rules in `/etc/sudoers` and in the files of `/etc/sudoers.d/`.

"Configure privileged access" at the exam means one of two things: put a user in a group that already has a rule, or write a rule.

## The quick way: the wheel group

RHEL ships this rule in `/etc/sudoers`:

```text
%wheel  ALL=(ALL)       ALL
```

It says that members of the group `wheel` may run any command as any user. So full administrator rights for a user are one command:

```bash
sudo usermod -aG wheel ada
```

The membership counts from the next login of `ada`.

## Read and write a rule

```text
ada     ALL=(ALL)       ALL
%ops    ALL=(root)      /usr/bin/systemctl restart httpd, /usr/bin/journalctl
bob     ALL=(ALL)       NOPASSWD: ALL
```

| Part | Meaning |
|---|---|
| `ada` or `%ops` | Who: a user, or a group with `%` in front. |
| first `ALL` | On which host. Always `ALL` on a single machine. |
| `(ALL)` or `(root)` | As which user the command may run. `(ALL:ALL)` also allows any group. |
| `NOPASSWD:` | Do not ask for the password. Applies to the commands after it. |
| the command list | `ALL`, or full paths separated by commas. |

How a command in the list is matched:

- `/usr/bin/journalctl` alone allows it with any arguments.
- `/usr/bin/systemctl restart httpd` allows exactly these arguments and nothing else.
- A command without a full path is a syntax error. Find the path with `command -v systemctl`.

When several rules match, the **last** one wins. Files in `/etc/sudoers.d/` are read after the main file, in alphabetical order.

## Edit safely with visudo

A syntax error in a sudo file can stop `sudo` from working for everyone. `visudo` opens the file in an editor and checks it before saving. If the check fails it asks what to do: `e` edits again, `x` leaves without saving.

```bash
sudo visudo                              # edit /etc/sudoers
sudo visudo -f /etc/sudoers.d/ops        # create or edit a drop-in file
sudo visudo -c                           # check all sudo files
sudo visudo -cf /tmp/ops                 # check one file anywhere
```

Prefer a drop-in file in `/etc/sudoers.d/`: it leaves the main file alone and is removed with one `rm`. `/etc/sudoers` includes that directory with a line near its end that reads `#includedir /etc/sudoers.d` or `@includedir /etc/sudoers.d`. The `#` form is not a comment. Do not remove it.

Rules for drop-in files:

- Owner `root`, mode `0440`. `visudo -f` creates the file that way.
- The name must not contain a dot and must not end in `~`. sudo skips such files without a word, so `ops.conf` does nothing.

To write a rule without an editor, build the file elsewhere, check it, then install it with the right owner and mode:

```bash
echo '%ops ALL=(ALL) NOPASSWD: ALL' > /tmp/ops
sudo visudo -cf /tmp/ops && sudo install -o root -g root -m 0440 /tmp/ops /etc/sudoers.d/ops
```

## Use and test sudo

```bash
sudo -l                                  # what may I run
sudo -l -U ada                           # what may ada run (as root)
sudo systemctl restart chronyd           # one command as root
sudo -u ada whoami                       # one command as ada
sudo -i                                  # a root login shell
sudo -k                                  # forget the cached password
sudo -n true                             # fail instead of asking: tests NOPASSWD
su - ada                                 # become ada to test from her side
```

Uses of `sudo` are in the journal (`sudo journalctl _COMM=sudo`) and in `/var/log/secure` when `rsyslog` runs.

## When it does not work

| Symptom | Cause | Fix |
|---|---|---|
| `ada is not in the sudoers file` | No rule matches, or the new group membership is not active yet | `sudo -l -U ada`. Log in again. |
| The drop-in file has no effect | A dot in the file name, or a wrong user or group name in the rule | Rename the file. Compare with `id ada`. |
| `syntax error` with a file name and line number | Missing comma, missing `=`, command without full path | `sudo visudo -f` on the file named in the message. |
| Still asked for a password with `NOPASSWD:` | A later rule without `NOPASSWD:` also matches and wins | Put the `NOPASSWD:` rule last, for example in a drop-in. |
| `sudo` is broken for everyone | Syntax error saved without `visudo` | Fix it from a shell that is already `root`. This is why you keep one open. |
## Exam traps

- Before you touch sudo files, open a second terminal with `sudo -i` and leave it open until `sudo visudo -c` passes.
- A group needs `%`. Without it, sudo looks for a user of that name and the rule never matches.
- `NOPASSWD:` has a colon and stands before the commands, after the bracket.
- Editing with `vim /etc/sudoers.d/x` skips the syntax check and leaves mode `0644`. Use `visudo -f`.
- "Without a password" is only met by `NOPASSWD:`. Adding the user to `wheel` still asks.- Test from the user's side: `sudo -l -U NAME`, or `su - NAME` and then `sudo -l`.

## Find it on the system

- `man sudoers`: search `/^EXAMPLES` for ready-made rules, and `/NOPASSWD`. The page is long, so search and do not scroll.
- `man visudo`, `man sudo`.
- The comments in `/etc/sudoers` itself show the `%wheel` rule and a commented `NOPASSWD` variant to copy.

## Try it

On `cp1`, as `student`. Keep a second terminal open with `sudo -i` while you do this.

```bash
sudo grep -E '^%wheel|includedir' /etc/sudoers
sudo useradd try-ops
echo 'try-ops ALL=(root) NOPASSWD: /usr/bin/systemctl is-active chronyd' > /tmp/try-ops
sudo visudo -cf /tmp/try-ops
sudo install -o root -g root -m 0440 /tmp/try-ops /etc/sudoers.d/try-ops
sudo visudo -c
sudo -l -U try-ops
sudo -u try-ops sudo -n /usr/bin/systemctl is-active chronyd    # allowed
sudo -u try-ops sudo -n /usr/bin/systemctl is-active sshd       # refused: other arguments
sudo rm /etc/sudoers.d/try-ops /tmp/try-ops
sudo userdel -r try-ops
sudo visudo -c
```

Then do the task for this topic.
