---
id: qa-11
title: Journal entries into a file and a secure copy to w1
domain: operate
competency: run-logs
host: cp1
minutes: 9
difficulty: 2
kind: build
snapshot: false
---

## Task

The journal of `cp1` holds entries that were logged with the identifier `rhone`.

1. The file `/opt/rhcsa/qa-11/rhone-errors.log` on `cp1` contains every journal entry with the identifier `rhone` and a priority of `err` or more severe. It contains no entry of a lower priority.
2. A copy of that file is in the directory `/opt/rhcsa/qa-11/inbox` on `w1`, under the same name. It was transferred over SSH.

Both directories belong to you.

## Hints

### Hint 1

`journalctl` filters by identifier and by priority; `man journalctl`, search for "identifier" and "priority". A priority given as a single level means that level and everything more severe.

### Hint 2

Reading the whole system journal needs root. Add `--no-pager` when the output goes into a file.

### Hint 3

`scp <file> <host>:<directory>/` copies over SSH; `sftp` and `rsync` do so as well. You already log in to `w1` without a password.

## Checks

- rhone-errors.log holds the rhone entries of priority err and above
- rhone-errors.log holds no entry of a lower priority
- The copy in /opt/rhcsa/qa-11/inbox on w1 is identical to the file on cp1

## Solution

```bash
sudo journalctl -t rhone -p err --no-pager > /opt/rhcsa/qa-11/rhone-errors.log
cat /opt/rhcsa/qa-11/rhone-errors.log

scp /opt/rhcsa/qa-11/rhone-errors.log w1:/opt/rhcsa/qa-11/inbox/
ssh w1 ls -l /opt/rhcsa/qa-11/inbox
```

Why it works: every journal entry carries fields; `-t` selects on the identifier a program logs under (here the tag given to `logger`), and `-p err` selects the priorities `err`, `crit`, `alert` and `emerg`, leaving out `warning` and below. The redirection is done by your own shell, so the file is written as you although `journalctl` runs as root. `scp` uses the SSH connection, with the same keys and the same encryption as `ssh`, and a trailing `/` on the target makes clear that it is a directory.
