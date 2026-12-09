---
id: qa-19
title: Key-based SSH login for a user and a stricter umask
domain: security
competency: sec-ssh
host: cp1
minutes: 9
difficulty: 2
kind: build
snapshot: false
---

## Task

The user `mekong` exists on `cp1` and on `w1`. It has no password on either machine, and `w1` does not accept password logins over SSH.

1. `mekong` on `cp1` has an SSH key pair without a passphrase, in the default location.
2. `mekong` on `cp1` can run `ssh mekong@w1` and is logged in without being asked for a password.
3. On `cp1`, files that `mekong` creates in a login shell get the mode `640` and directories the mode `750`. Other users are not affected.

The SSH server configuration of both machines stays as it is.

## Hints

### Hint 1

Become the user first: `sudo -i -u mekong`. `ssh-keygen` then writes the pair to `~/.ssh/`. The public half is the file that ends in `.pub`.

### Hint 2

The server looks for public keys in `~/.ssh/authorized_keys` of the account you log in to. `ssh-copy-id` puts a key there but needs a password login, which `w1` refuses. Place the line there yourself with `sudo` on `w1`: directory mode 700, file mode 600, both owned by `mekong`.

### Hint 3

The mode of a new file is 666 minus the umask, of a new directory 777 minus the umask. A `umask` line at the end of `~/.bashrc` of the user applies to that user only.

## Checks

- User mekong on cp1 has an SSH key pair
- mekong logs in from cp1 to w1 as mekong with the key and no password
- A login shell of mekong on cp1 has the umask 027

## Solution

```bash
sudo -u mekong ssh-keygen -t ed25519 -N '' -f /home/mekong/.ssh/id_ed25519
sudo cat /home/mekong/.ssh/id_ed25519.pub        # copy this one line

ssh w1
sudo install -d -m 700 -o mekong -g mekong /home/mekong/.ssh
echo 'PASTE-THE-PUBLIC-KEY-LINE-HERE' | sudo tee /home/mekong/.ssh/authorized_keys
sudo chown mekong:mekong /home/mekong/.ssh/authorized_keys
sudo chmod 600 /home/mekong/.ssh/authorized_keys
sudo restorecon -Rv /home/mekong/.ssh
exit

echo 'umask 027' | sudo tee -a /home/mekong/.bashrc
sudo -i -u mekong ssh -o StrictHostKeyChecking=accept-new mekong@w1 hostname
sudo -i -u mekong bash -lc umask
```

Why it works: `sshd` accepts a login when the client proves it holds the private key that matches a line in `~/.ssh/authorized_keys` of the target account. With its default `StrictModes yes` it ignores that file when the directory or the file is writable by anyone else, hence 700 and 600 and the right owner; `restorecon` gives the files the SELinux type `ssh_home_t` that `sshd` is allowed to read. Where password logins are allowed, `ssh-copy-id mekong@w1` does all of this in one step. A umask of 027 removes write for the group and everything for others: 666 becomes 640 and 777 becomes 750. In `~/.bashrc` it applies to this user alone; `/etc/profile.d/` would change it for everyone.

Not verified on a real machine: that password authentication is disabled in `sshd` on the cloud image (the task text assumes it; if it is enabled the task is still solved the same way), that `sshd` accepts a key login to an account whose password is locked (it does with the default `UsePAM yes`), and that the default `~/.bash_profile` copied from `/etc/skel` sources `~/.bashrc` so that a login shell picks up the umask.
