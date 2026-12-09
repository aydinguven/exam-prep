---
id: sys-sched-01
title: Schedule a cron job for a user and deny that user the at command
domain: deploy
competency: sys-sched
host: cp1
minutes: 8
difficulty: 1
kind: build
snapshot: false
---

## Task

On `cp1` the user `hazel` exists, and so does the script `/opt/rhcsa/sys-sched-01/hazel-report.sh`.

1. Schedule the script as a cron job **of the user `hazel`** (in that user's own crontab, not in a system file). It must run at **02:30 on Monday to Friday** and on no other day. It is the only job in that crontab.
2. The user `hazel` must **not** be allowed to use the `at` command. Every other user who can use `at` today must keep that right.

## Hints

### Hint 1

`crontab -e` edits your own crontab; root can edit another user's with `crontab -e -u <user>` and list it with `crontab -l -u <user>`.

### Hint 2

The five time fields are minute, hour, day of month, month, day of week. `man 5 crontab` has the table; `/etc/crontab` shows it as a comment. Monday to Friday is `1-5`.

### Hint 3

`man at` explains two files: `/etc/at.allow` and `/etc/at.deny`, one user name per line. If `at.allow` exists, only the users in it may use `at` and `at.deny` is ignored. If only `at.deny` exists, everybody except the users in it may.

## Checks

- The crontab of hazel runs hazel-report.sh at 02:30 on Monday to Friday
- The crontab of hazel holds exactly one job
- hazel is not allowed to use at
- The lab user is still allowed to use at

## Solution

```bash
sudo crontab -e -u hazel
```

Add this line, save and quit:

```text
30 2 * * 1-5 /opt/rhcsa/sys-sched-01/hazel-report.sh
```

```bash
sudo crontab -l -u hazel
echo hazel | sudo tee -a /etc/at.deny
sudo -u hazel at now + 1 minute         # "You do not have permission to use at."
```

Without an editor: `echo '30 2 * * 1-5 /opt/rhcsa/sys-sched-01/hazel-report.sh' | sudo crontab -u hazel -`

Why it works: every user has a crontab under `/var/spool/cron/`, and `crond` runs its lines as that user; a user crontab has no user field, unlike `/etc/crontab`. The fields `30 2 * * 1-5` mean minute 30, hour 2, any day of the month, any month, weekdays 1 to 5. The lab has no `/etc/at.allow`, so `/etc/at.deny` decides: adding `hazel` there blocks that one user and leaves the others alone. Creating `/etc/at.allow` instead would lock out everybody who is not listed in it.

Not verified on a real machine: that `/etc/at.allow` is absent and `/etc/at.deny` is present and empty on a fresh the RHEL 10 family, as on earlier releases.
