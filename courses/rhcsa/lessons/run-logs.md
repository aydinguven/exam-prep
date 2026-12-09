---
id: run-logs
title: Logs, journals, services and secure file transfer
domain: operate
competency: run-logs
order: 3
minutes: 25
---

## The idea

When something fails, the reason is written down somewhere. RHEL has two places. The **journal** is a binary log kept by `systemd-journald`: it collects kernel messages, everything services print, and what programs send to syslog. You read it with `journalctl`. The classic **text files** in `/var/log` are written by `rsyslog`, which receives the same messages and sorts them into files.

A **service** is a program that systemd starts and watches, described by a unit such as `sshd.service`. `systemctl` starts, stops and reports on it, and its status view shows the last journal lines of that service.

To move files between machines, use the tools that run over ssh: `scp`, `sftp` and `rsync`. They encrypt everything and use the same login and keys as `ssh`.

## Read the journal

```bash
journalctl                           # everything, oldest first, in a pager
journalctl -e                        # jump to the end
journalctl -n 20 --no-pager          # the last 20 lines, no pager
journalctl -f                        # follow new messages (Ctrl+c stops)
journalctl -u sshd                   # one unit
journalctl -b                        # this boot only; -b -1 is the boot before
journalctl -k                        # kernel messages
journalctl -p err                    # priority err and more severe
journalctl -t polaris                # by syslog identifier (the program's tag)
journalctl --since "1 hour ago"      # also --until, and dates like "2026-12-09 08:00"
logger -t try-note "a test message"  # write an entry yourself
```

Options combine: each one narrows the result. Priorities from most to least severe: `emerg` (0), `alert`, `crit`, `err` (3), `warning`, `notice`, `info`, `debug` (7). `-p err` shows 0 to 3. An ordinary user sees only their own messages unless they are in the group `wheel` or `adm`, so use `sudo`.

## The files in /var/log

| File | Content |
|---|---|
| `/var/log/messages` | most system messages |
| `/var/log/secure` | logins, `sudo`, `sshd` authentication |
| `/var/log/cron` | scheduled jobs |
| `/var/log/audit/audit.log` | SELinux denials and other audit events |

The first three exist only when `rsyslog` runs. It is not on the lab's package list and the cloud image may not have it: `systemctl status rsyslog` tells you. Its rules are in `/etc/rsyslog.conf`. Search these files with `grep`, watch them with `tail -f`.

## Preserve the journal

By default journald works with `Storage=auto`: it writes to `/var/log/journal` if that directory exists, otherwise to `/run/log/journal`, which is memory and is empty after a reboot. To keep the journal across reboots, say so in a drop-in file:

```bash
sudo mkdir -p /etc/systemd/journald.conf.d
printf '[Journal]\nStorage=persistent\n' | sudo tee /etc/systemd/journald.conf.d/persist.conf
sudo systemctl restart systemd-journald
sudo journalctl --flush              # move what is in /run to disk
ls /var/log/journal                  # a directory named after the machine id
journalctl --disk-usage
```

Older guides edit `/etc/systemd/journald.conf` directly. That also works if the file is there; on recent systemd versions the shipped defaults may live under `/usr/lib/systemd/` instead, so check with `ls` and prefer the drop-in. `SystemMaxUse=200M` in the same section limits the size. The header `[Journal]` is required.

## Start, stop and check services

```bash
systemctl status sshd                # state, PID, last log lines
systemctl is-active sshd             # one word, good for scripts
systemctl is-enabled sshd            # will it start at boot
sudo systemctl start chronyd
sudo systemctl stop chronyd
sudo systemctl restart chronyd       # stop, then start
sudo systemctl reload sshd           # reread the configuration, keep running
sudo systemctl enable --now chronyd  # start now and at every boot
systemctl --failed                   # units that did not start
systemctl list-units --type=service --state=running
sudo ss -tlnp                        # which process listens on which TCP port
```

In the status output, `Loaded:` shows the unit file and whether it is enabled, and `Active:` shows whether it runs now. These are independent: `start` does not survive a reboot, `enable` does not start anything now. When a service fails to start, `journalctl -u NAME -e` nearly always names the line of the configuration file that is wrong.

## Copy files securely

```bash
scp report.txt w1:/tmp/                   # local to remote
scp w1:/etc/hostname ./w1-hostname        # remote to local
scp -r conf ada@w1:/srv/backup/           # a directory, as another user

sftp w1                                   # interactive
#   ls, cd, get FILE, put FILE, lls, lcd, bye
sftp w1:/etc/hostname /tmp/               # fetch one file without the dialogue

rsync -av conf/ w1:/srv/backup/conf/      # copy only what changed, keep attributes
```

The side with `host:` in front is the remote one. A relative remote path starts in the home directory of the remote user. You need write permission in the target directory as the remote user: `scp` cannot use `sudo` on the other side. `rsync` must be installed on both machines and is not on the lab's package list (`sudo dnf install -y rsync`).

## Exam traps

- `-p err` includes `crit`, `alert` and `emerg`. Only `err` is `-p err..err`.- A changed `journald.conf` does nothing until `systemd-journald` is restarted.
- `Storage=persistent` without the `[Journal]` header is ignored.
- `systemctl start` alone fails the "after a reboot" check. Use `enable --now`.- `scp -p` keeps times and modes, `scp -P` sets the port. `ssh` uses small `-p` for the port.
- `scp file w1` without a colon makes a local copy named `w1`.
- A trailing slash on the `rsync` source means "the content of", without it the directory itself is copied.

## Find it on the system

- `man journalctl`: every filter, with examples at the end.
- `man journald.conf`: `Storage=`, `SystemMaxUse=`, and where drop-in files go.
- `man systemctl`, `man scp`, `man sftp`, `man rsync`, `man logger`.

## Try it

On `cp1`, as `student`:

```bash
logger -t try-note -p user.err "try-note error line"
logger -t try-note -p user.info "try-note info line"
sudo journalctl -t try-note --no-pager
sudo journalctl -t try-note -p err --no-pager
sudo journalctl -u sshd -b -n 5 --no-pager
journalctl --disk-usage
ls -d /var/log/journal /run/log/journal
systemctl is-active rsyslog; ls /var/log

systemctl status chronyd --no-pager
systemctl is-enabled chronyd; systemctl is-active chronyd
sudo ss -tlnp | head -n 5

echo "from cp1" > /tmp/try-copy.txt
scp /tmp/try-copy.txt w1:/tmp/
scp w1:/tmp/try-copy.txt /tmp/try-copy-back.txt
cat /tmp/try-copy-back.txt
ssh w1 rm /tmp/try-copy.txt; rm /tmp/try-copy.txt /tmp/try-copy-back.txt
```

Then do the task for this topic.
