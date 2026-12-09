---
id: run-logs-01
title: Keep the journal across reboots, extract entries and copy files with ssh
domain: operate
competency: run-logs
host: cp1
minutes: 12
difficulty: 2
kind: build
snapshot: false
---

## Task

Work on `cp1`.

1. Configure the systemd journal so that it is kept across reboots: set `Storage=persistent` in the journald configuration, and make the running journal service use it. Do not reboot.
2. A program logs to the journal with the identifier (tag) `polaris`. Save all of its entries of priority `err` **and more severe** to `/opt/rhcsa/run-logs-01/polaris-errors.log`. Entries of lower priority must not be in the file.
3. The server `w1` holds the file `/opt/rhcsa/run-logs-01/polaris-remote.conf`. Copy it over the network, encrypted, to `/opt/rhcsa/run-logs-01/polaris-remote.conf` on `cp1`.
4. Copy `polaris-errors.log` from `cp1` to the directory `/opt/rhcsa/run-logs-01/inbox/` on `w1`, in the same secure way.

You can log in from `cp1` to `w1` as your own user without a password, and your user owns the two directories.

## Hints

### Hint 1

`man journald.conf` describes `Storage=`. The setting goes in the `[Journal]` section of `/etc/systemd/journald.conf` or of a file in `/etc/systemd/journald.conf.d/`. The service is `systemd-journald`.

### Hint 2

`journalctl -t <identifier>` selects by tag and `-p <priority>` selects that priority and everything more severe. `journalctl` output can be redirected like any other.

### Hint 3

`scp <source> <destination>` copies over ssh; a remote side is written `host:/path`. `sftp` and `rsync -e ssh` are the alternatives.

## Checks

- The journald configuration sets Storage=persistent
- The journal is being written below /var/log/journal
- polaris-errors.log holds the three polaris entries of priority err and above
- polaris-errors.log holds no entry of lower priority
- polaris-remote.conf on cp1 is identical to the file on w1
- polaris-errors.log has been copied to the inbox directory on w1

## Solution

```bash
sudo mkdir -p /etc/systemd/journald.conf.d
printf '[Journal]\nStorage=persistent\n' | sudo tee /etc/systemd/journald.conf.d/polaris.conf
sudo systemctl restart systemd-journald
sudo journalctl --flush
ls /var/log/journal

cd /opt/rhcsa/run-logs-01
sudo journalctl -t polaris -p err > polaris-errors.log
cat polaris-errors.log

scp w1:/opt/rhcsa/run-logs-01/polaris-remote.conf /opt/rhcsa/run-logs-01/
scp polaris-errors.log w1:/opt/rhcsa/run-logs-01/inbox/
ssh w1 ls -l /opt/rhcsa/run-logs-01/inbox
```

Why it works: with the default `Storage=auto`, journald writes to `/var/log/journal` only if that directory exists and otherwise to `/run/log/journal`, which is memory and is lost at reboot. `Storage=persistent` makes journald create and use `/var/log/journal` itself, so the result no longer depends on a directory someone may delete. The service reads its configuration when it starts, so it has to be restarted, and `journalctl --flush` moves what was collected in `/run` so far to disk. Priorities are ordered from `emerg` (0) to `debug` (7); `-p err` means "err and everything more severe", which is why the `crit` entry is included and the `warning` and `info` entries are not. `-t` matches the syslog identifier, the name a program logs under. `scp` runs over ssh, so the copy is encrypted and uses the same keys as your login; the side with `host:` in front is the remote one.

Not verified on a real machine: whether the cloud image already has `/var/log/journal` (then the journal was persistent through `Storage=auto` before the task, and only the explicit setting is new), and that `systemd-analyze cat-config systemd/journald.conf`, which the first check uses, prints the drop-in files on systemd 257.
