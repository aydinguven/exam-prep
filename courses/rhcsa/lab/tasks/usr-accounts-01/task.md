---
id: usr-accounts-01
title: Create users and a group and set password aging
domain: users
competency: usr-accounts
host: cp1
minutes: 10
difficulty: 2
kind: build
snapshot: false
---

## Task

Create these local accounts on `cp1`:

1. A group `gemini` with the GID **4270**.
2. A user `castor` with the UID **4271**. `gemini` is a supplementary group of `castor`; the primary group stays the user's own private group.
3. A user `pollux` who also has `gemini` as a supplementary group and has the login shell `/sbin/nologin`.
4. A user `mira` who is **not** a member of `gemini` and whose account expires on **2027-12-31**.
5. Set the password of `castor` to `Tw1nStars-4271`. For this user, a password must be kept for at least **2** days, must be changed after at most **60** days, and the warning starts **10** days before it runs out.
6. `castor` must be forced to choose a new password at the first login.

## Hints

### Hint 1

`groupadd -g`, `useradd -u`, `useradd -G` (supplementary groups), `useradd -s` (shell), `useradd -e` (account expiry date). `usermod -aG` adds a group to an existing user.

### Hint 2

Password aging is `chage`: `-m` minimum days, `-M` maximum days, `-W` warning days, `-E` account expiry, `-l` to list what is set. The values live in `/etc/shadow`.

### Hint 3

`chage -d 0 <user>` sets "last changed" to day 0, which the system reads as "must change now". Do it after setting the password, because setting a password writes today's date into the same field.

## Checks

- The group gemini exists with GID 4270
- castor has UID 4271 and gemini as a supplementary group
- pollux is a member of gemini and has the login shell /sbin/nologin
- mira exists and is not a member of gemini
- The account mira expires on 2027-12-31
- castor has a password set
- The password of castor has a minimum age of 2, a maximum age of 60 and a warning period of 10 days
- castor must change the password at the next login

## Solution

```bash
sudo groupadd -g 4270 gemini
sudo useradd -u 4271 -G gemini castor
sudo useradd -G gemini -s /sbin/nologin pollux
sudo useradd -e 2027-12-31 mira
echo 'castor:Tw1nStars-4271' | sudo chpasswd
sudo chage -m 2 -M 60 -W 10 castor
sudo chage -d 0 castor
id castor pollux mira
sudo chage -l castor
sudo chage -l mira
```

Why it works: `useradd` creates a private group with the user's name as the primary group, and `-G` adds supplementary groups on top of it. Capital `-G` is the one to remember: small `-g` would replace the primary group. For an existing user it is `usermod -aG`; without `-a` the list replaces all current supplementary groups. `/sbin/nologin` as a shell lets the account own files and run services but refuses an interactive login. Account expiry (`useradd -e`, `chage -E`) is a date after which the account is locked whatever the password; password aging is a separate thing and is counted in days since the last change. `chpasswd` reads `user:password` lines, which works in a script, while `passwd castor` asks interactively. Both store today's date as the last change, so `chage -d 0` comes last. Defaults for new users are in `/etc/login.defs` (`PASS_MAX_DAYS` and friends); `chage` changes one existing user.

Not verified on a real machine: that `chpasswd` accepts this password for root without a quality complaint on the RHEL 10 family. The check only requires that a password is set.
