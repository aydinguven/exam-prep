---
id: usr-accounts-02
title: Set password aging defaults and lock, modify and delete accounts
domain: users
competency: usr-accounts
host: cp1
minutes: 10
difficulty: 2
kind: build
snapshot: false
---

## Task

On `cp1` the users `beryl`, `agate` and `quartz` and the groups `kunzite` and `morganite` exist.

1. Every account that is created **from now on** must get these password aging values by default: a password is valid for at most **45** days, must be kept for at least **3** days, and the warning starts **9** days before it runs out. Accounts that exist already keep their values.
2. Create the user `onyx`. It must have exactly these aging values, received from the defaults.
3. Lock the password of `beryl`, so that nobody can log in with it. The account and its stored password must remain.
4. Change `agate`: the login shell is `/bin/sh`, and `kunzite` is its one and only supplementary group. The primary group stays as it is.
5. Delete the user `quartz` together with its home directory.

## Hints

### Hint 1

Defaults for new accounts are not set with `chage`, which changes one existing user. `useradd` reads them from a configuration file; `man useradd` names it in the section FILES, and `man login.defs` describes the settings whose names start with `PASS_`.

### Hint 2

`usermod` has an option to lock a password, one for the shell and one for the list of supplementary groups. Without `-a`, the group option replaces the whole list, which is what you want here.

### Hint 3

`userdel` alone leaves the home directory behind; one option removes it too. Check the results with `sudo chage -l onyx`, `sudo passwd -S beryl`, `id agate` and `getent passwd quartz`.

## Checks

- New accounts get a maximum age of 45, a minimum age of 3 and a warning period of 9 days by default
- onyx exists with a maximum age of 45, a minimum age of 3 and a warning period of 9 days
- The password of beryl is locked and still stored
- agate has the login shell /bin/sh
- kunzite is the only supplementary group of agate
- quartz and its home directory are gone

## Solution

Edit `/etc/login.defs` with `sudo vim` and set the three existing lines to:

```text
PASS_MAX_DAYS   45
PASS_MIN_DAYS   3
PASS_WARN_AGE   9
```

```bash
grep -E '^PASS_' /etc/login.defs
sudo useradd onyx
sudo chage -l onyx
sudo usermod -L beryl                 # or: sudo passwd -l beryl
sudo passwd -S beryl
sudo usermod -s /bin/sh -G kunzite agate
id agate; getent passwd agate
sudo userdel -r quartz
```

Why it works: `useradd` copies `PASS_MAX_DAYS`, `PASS_MIN_DAYS` and `PASS_WARN_AGE` from `/etc/login.defs` into the new line in `/etc/shadow` at the moment the account is created. That is why the order matters (file first, then `onyx`) and why existing users are not affected; for those you use `chage`. Locking puts a `!` in front of the password hash in `/etc/shadow`: no password can match any more, but the hash is still there and `usermod -U` brings it back. A lock does not stop a login with an ssh key; for that the account has to expire (`usermod -e 1`). `usermod -G` without `-a` sets the complete list of supplementary groups, so `morganite` disappears from it. `userdel -r` removes the home directory and the mail spool along with the account.

Not verified on a real machine: that `/etc/login.defs` on the RHEL 10 family contains the three `PASS_` lines uncommented, as on earlier releases (if one is missing, add it), and that `/bin/sh` is listed in `/etc/shells`.
