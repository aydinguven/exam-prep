---
id: qa-08
title: Users, a group and password aging on w1
domain: users
competency: usr-accounts
host: w1
minutes: 10
difficulty: 2
kind: build
snapshot: false
---

## Task

On `w1`:

1. The group `yukon` exists with GID **3410**.
2. The user `indus` exists with UID **3411**. `yukon` is a supplementary group of `indus`, not the primary group.
3. The user `ganges` exists with UID **3412** and a non-interactive login shell (`/sbin/nologin`). `ganges` is not a member of `yukon`.
4. The password of `indus` is `Flow-3411-east`. It expires after **60 days**.
5. `indus` must change the password at the first login.

## Hints

### Hint 1

`groupadd -g`, `useradd -u -G -s`. `id indus` shows the result. `man useradd` lists the options.

### Hint 2

`chage -M <days> <user>` sets the maximum age of a password and `chage -d 0 <user>` marks it as expired so that it must be changed at the next login. `chage -l <user>` shows the values.

### Hint 3

Set the password first and the forced change last: setting a password stores today's date as the day of the last change.

## Checks

- Group yukon exists on w1 with GID 3410
- User indus has UID 3411 and yukon as a supplementary group
- User ganges has UID 3412, the shell /sbin/nologin and is not in yukon
- The password of indus expires after 60 days
- User indus has a password and must change it at the next login

## Solution

```bash
ssh w1
sudo groupadd -g 3410 yukon
sudo useradd -u 3411 -G yukon indus
sudo useradd -u 3412 -s /sbin/nologin ganges
id indus; id ganges

echo 'indus:Flow-3411-east' | sudo chpasswd
sudo chage -M 60 indus
sudo chage -d 0 indus
sudo chage -l indus
exit
```

Why it works: `-G` sets supplementary groups while the primary group stays the private group that `useradd` creates with the user. `/sbin/nologin` as the shell refuses interactive logins but leaves the account usable for services and file ownership. Password aging is stored per user in `/etc/shadow`: `chage -M` writes the maximum age and `chage -d 0` sets the date of the last change to "never", which the login programs treat as "change it now". Everything is in `/etc/passwd`, `/etc/group` and `/etc/shadow`, so it survives a reboot.
