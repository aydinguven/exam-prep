---
id: usr-accounts
title: Local users, groups and password aging
domain: users
competency: usr-accounts
order: 1
minutes: 25
---

## The idea

A user account is one line in `/etc/passwd`: a name, a number (the UID), a primary group, a home directory and a login shell. The password is not there. Its hash and the aging rules are in `/etc/shadow`, which only `root` can read. Groups are lines in `/etc/group`.

| File | One line holds |
|---|---|
| `/etc/passwd` | `name:x:UID:GID:comment:home:shell` |
| `/etc/shadow` | name, password hash, last change, minimum, maximum, warning, inactive, expiry |
| `/etc/group` | `name:x:GID:member,member` |
| `/etc/login.defs` | defaults for **new** accounts: UID range, `PASS_MAX_DAYS`, `PASS_MIN_DAYS`, `PASS_WARN_AGE` |
| `/etc/skel/` | files copied into every new home directory |

Every user has exactly one **primary** group (the GID in `/etc/passwd`, owner of the files they create) and any number of **supplementary** groups. On RHEL, `useradd` creates a private group with the user's name as the primary group.

Never edit these files by hand at the exam. The commands below keep them consistent.

## Users

```bash
sudo useradd ada                         # home /home/ada, private group ada, shell bash
sudo useradd -u 3001 -c "Ada L" ada      # fixed UID, comment
sudo useradd -G wheel,staff ada          # supplementary groups (they must exist)
sudo useradd -g staff ada                # staff as PRIMARY group, no private group
sudo useradd -s /sbin/nologin -d /srv/app app   # no login, other home directory
sudo useradd -e 2027-12-31 temp          # account expires on that date

sudo usermod -aG staff ada               # ADD a supplementary group
sudo usermod -G staff ada                # REPLACE the list with staff only
sudo usermod -s /bin/bash ada            # most useradd options work here too
sudo usermod -L ada                      # lock the password; -U unlocks

sudo userdel ada                         # the home directory stays
sudo userdel -r ada                      # home directory and mail spool go too

id ada                                   # UID, primary group, all groups
getent passwd ada                        # the passwd line
```

## Groups

```bash
sudo groupadd staff
sudo groupadd -g 5000 staff              # fixed GID
sudo groupmod -n crew staff              # rename
sudo gpasswd -a ada crew                 # add a member (same as usermod -aG)
sudo gpasswd -d ada crew                 # remove a member
sudo groupdel crew
getent group crew                        # the group line with its members
```

A new membership counts from the user's next login. `id ada` (with the name) reads the files and shows it at once. `id` without a name shows the groups of the running session. A group that is still some user's primary group cannot be deleted.

## Passwords

```bash
sudo passwd ada                          # asks twice
echo 'ada:S3cret-pass' | sudo chpasswd   # without a dialogue, good in scripts
```

`root` may set any password, and a warning about a weak one does not stop it. Older guides use `passwd --stdin`. Whether the `passwd` of RHEL 10 still accepts it is not verified here: check `man passwd`, or use `chpasswd`, which is certain.

## Password aging

Aging is counted in days from the last password change.

```bash
sudo chage -l ada                        # show everything
sudo chage -M 90 ada                     # must change after at most 90 days
sudo chage -m 2 ada                      # must wait 2 days between changes
sudo chage -W 7 ada                      # warn 7 days before
sudo chage -I 14 ada                     # lock the account 14 days after the password ran out
sudo chage -E 2027-12-31 ada             # account expiry date; -E -1 removes it
sudo chage -d 0 ada                      # force a new password at the next login
sudo chage -m 2 -M 90 -W 7 ada           # several at once
```

| Option | `chage -l` line | Field in `/etc/shadow` |
|---|---|---|
| `-d` | Last password change | 3 |
| `-m` | Minimum number of days between password change | 4 |
| `-M` | Maximum number of days between password change | 5 |
| `-W` | Number of days of warning before password expires | 6 |
| `-I` | Password inactive | 7 |
| `-E` | Account expires | 8 |

Two different things expire. The **password** expires `-M` days after the last change, and the user can still log in and is made to choose a new one. The **account** expires on the `-E` date, and then no login works at all.

`chage` changes one existing user. "All new users must change their password every 60 days" is a different task: edit `PASS_MAX_DAYS 60` in `/etc/login.defs`. It does not touch accounts that already exist.

## Exam traps

- `usermod -G` without `-a` removes the user from every other supplementary group, including `wheel`.
- Capital `-G` is supplementary, small `-g` is primary. Capital `-M` is maximum, small `-m` is minimum.
- Set the password before `chage -d 0`: setting a password writes today's date as the last change and undoes the forced change.
- `useradd -G` fails when a group does not exist. Create the groups first.
- "Cannot log in interactively" means the shell `/sbin/nologin`, not a locked password.
- `userdel` without `-r` leaves the home directory behind. Dates are written `YYYY-MM-DD`.
- Check every account with `id NAME` and `sudo chage -l NAME` before moving on.

## Find it on the system

- `man useradd`, `man usermod`, `man userdel`, `man groupadd`, `man gpasswd`.
- `man chage`: every option on one screen.
- `man 5 passwd`, `man 5 shadow` and `man 5 group` explain the fields.
- `man login.defs`, and the comments inside `/etc/login.defs`.
## Try it

On `cp1`, as `student`. All names start with `try-` and are removed at the end.

```bash
sudo groupadd try-crew
sudo useradd -G try-crew -c "Try user" try-vela
sudo useradd -s /sbin/nologin try-norma
id try-vela; id try-norma
getent passwd try-vela try-norma
getent group try-crew

sudo usermod -aG try-crew try-norma
getent group try-crew

echo 'try-vela:Try-Pass-2026x' | sudo chpasswd
sudo chage -m 1 -M 30 -W 5 try-vela
sudo chage -E 2027-06-30 try-vela
sudo chage -d 0 try-vela
sudo chage -l try-vela
sudo grep '^try-vela:' /etc/shadow
grep -E '^PASS_' /etc/login.defs

sudo userdel -r try-vela
sudo userdel -r try-norma
sudo groupdel try-crew
```

Then do the task for this topic.
