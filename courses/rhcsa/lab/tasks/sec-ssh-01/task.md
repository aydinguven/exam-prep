---
id: sec-ssh-01
title: Set up key-based ssh for a user and give that user a default umask
domain: security
competency: sec-ssh
host: cp1
minutes: 12
difficulty: 2
kind: build
snapshot: false
---

## Task

The user `poplar` exists on `cp1` and on `w1`, on both without a password.

1. On `cp1`, create an **ed25519** key pair for `poplar` in the default location (`/home/poplar/.ssh/id_ed25519`), without a passphrase.
2. Make `poplar` on `cp1` able to log in as `poplar` on `w1` with that key, without being asked for a password.
3. On `cp1`, files that `poplar` creates in a login shell must by default be readable by the group and closed to others: the default umask of `poplar` must be `027`. The umask of every other user stays as it is.

The lab machines do not accept password logins over ssh, so `ssh-copy-id` cannot be used for `poplar`. Install the public key through your own access: you can `ssh w1` as the lab user and use `sudo` there.

Test with `sudo -iu poplar ssh w1 hostname`.

## Hints

### Hint 1

Become the user to create the key, so that the files get the right owner: `sudo -iu poplar`, then `ssh-keygen -t ed25519`. An empty passphrase is two times Enter, or `-N ''`.

### Hint 2

Key login works when the public key (the `.pub` file, one line) is a line in `~/.ssh/authorized_keys` of the target user on the target machine. `sshd` ignores the file unless `.ssh` (mode 700) and `authorized_keys` (mode 600) belong to that user. `man sshd`, section "AUTHORIZED_KEYS FILE FORMAT" and "FILES".

### Hint 3

A umask for one user goes into a file that this user's shell reads at login: `~/.bash_profile` or `~/.bashrc`. A line `umask 027` is enough. Check with `sudo -iu poplar` and then `umask`.

## Checks

- poplar on cp1 has an ed25519 key pair
- poplar logs in to w1 as poplar with the key and without a password
- A login shell of poplar on cp1 has the umask 027
- The umask of the lab user is unchanged

## Solution

```bash
sudo -iu poplar ssh-keygen -t ed25519 -N '' -f /home/poplar/.ssh/id_ed25519

# Install the public key on w1 through the lab user's sudo there.
sudo cat /home/poplar/.ssh/id_ed25519.pub | ssh w1 'sudo install -d -m 700 -o poplar -g poplar /home/poplar/.ssh && sudo tee -a /home/poplar/.ssh/authorized_keys >/dev/null'
ssh w1 'sudo chown poplar:poplar /home/poplar/.ssh/authorized_keys && sudo chmod 600 /home/poplar/.ssh/authorized_keys && sudo restorecon -R /home/poplar/.ssh'

sudo -iu poplar ssh w1 hostname         # answer "yes" to the host key question once

echo 'umask 027' | sudo tee -a /home/poplar/.bashrc
sudo -iu poplar bash -c 'umask; touch t; ls -l t; rm t'
```

Where a password login is possible, the second step is one command, run as the user: `ssh-copy-id w1`.

Why it works: `sshd` on `w1` accepts a login for `poplar` when the client proves it holds the private key that belongs to a public key listed in `/home/poplar/.ssh/authorized_keys`. It refuses the file if somebody else could have written it, hence the owner and the modes; `restorecon` gives it the SELinux type `ssh_home_t` that `sshd` may read. The umask is a property of a process, inherited from the shell: bits set in the umask are removed from new files, so `027` gives files 640 and directories 750. `~/.bashrc` is read by `~/.bash_profile` at login, so one line there covers login and other interactive shells of that user only; `/etc/profile` or `/etc/login.defs` would change it for everybody.

Not verified on a real machine: that the default `~/.bash_profile` on the RHEL 10 family still reads `~/.bashrc` (if it does not, put the line in `~/.bash_profile`), and that `runuser -l poplar -c umask`, which the check uses, reads the same files as an ssh login.
