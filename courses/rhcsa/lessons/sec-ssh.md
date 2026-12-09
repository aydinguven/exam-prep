---
id: sec-ssh
title: SSH keys and default file permissions
domain: security
competency: sec-ssh
order: 1
minutes: 20
---

## The idea

This lesson covers two small topics from the security objectives.

**Key-based authentication.** Instead of a password, ssh can use a **key pair**: a **private key** that stays on the client and a **public key** that you may give to anyone. The server keeps a list of public keys per user in `~/.ssh/authorized_keys`. At login the client proves that it holds the private key that matches one of them, and no password is asked.

**Default file permissions.** Every process has a **umask**: a set of permission bits that are taken away from each new file and directory it creates. The umask is why a new file is 644 and not 666.

## Create a key pair

Run this as the user who will log in, not as root:

```bash
ssh-keygen -t ed25519                            # asks for a file name and a passphrase
ssh-keygen -t ed25519 -N '' -f ~/.ssh/id_ed25519 # no questions: empty passphrase, default file
ls -l ~/.ssh
```

This writes `~/.ssh/id_ed25519` (private, mode 600) and `~/.ssh/id_ed25519.pub` (public). A passphrase encrypts the private key on disk; for unattended logins in an exam task, leave it empty unless told otherwise.

To create a key for another user: `sudo -iu poplar ssh-keygen -t ed25519 -N '' -f /home/poplar/.ssh/id_ed25519`.

## Install the public key on the server

When a password login to the server works, one command does everything:

```bash
ssh-copy-id poplar@w1                  # appends your public key to poplar's authorized_keys on w1
ssh poplar@w1 hostname                 # no password now
```

When password logins are refused, put the key there yourself through some other access (for example an administrator with `sudo` on the server):

```bash
sudo install -d -m 700 -o poplar -g poplar /home/poplar/.ssh
sudo tee -a /home/poplar/.ssh/authorized_keys < id_ed25519.pub >/dev/null
sudo chown poplar:poplar /home/poplar/.ssh/authorized_keys
sudo chmod 600 /home/poplar/.ssh/authorized_keys
sudo restorecon -R /home/poplar/.ssh   # the SELinux type sshd may read
```

`sshd` ignores the file if anybody other than the owner could have written it:

| Path on the server | Owner | Mode |
|---|---|---|
| the home directory | the user | not writable by group or others |
| `~/.ssh` | the user | 700 |
| `~/.ssh/authorized_keys` | the user | 600 |
| `~/.ssh/id_ed25519` (on the client) | the user | 600 |

## When the key is not accepted

```bash
ssh -v poplar@w1 2>&1 | grep -i -E 'offering|accepted|denied'   # which keys the client tries
ssh -i ~/.ssh/other_key poplar@w1                               # use a key that is not in the default place
sudo journalctl -u sshd -n 20                                   # on the server: the reason
```

The server side is configured in `/etc/ssh/sshd_config` and the drop-in files in `/etc/ssh/sshd_config.d/`. The settings that matter here:

```text
PubkeyAuthentication yes
PasswordAuthentication no
PermitRootLogin prohibit-password
```

After a change, test and reload: `sudo sshd -t && sudo systemctl reload sshd`. `sshd -t` prints nothing when the syntax is right. For each setting the first value `sshd` reads wins, and the drop-in files are read before the rest of the main file; check this with `man sshd_config` (keyword `Include`) and look at the result with `sudo sshd -T | grep -i passwordauth`.

## The umask

New files start from 666 and new directories from 777. The bits set in the umask are removed.

| umask | New file | New directory | Meaning |
|---|---|---|---|
| `022` | 644 | 755 | group and others may read (the usual default) |
| `027` | 640 | 750 | group may read, others nothing |
| `077` | 600 | 700 | owner only |
| `002` | 664 | 775 | group may write |

```bash
umask                  # show the current value
umask -S               # the same in letters: u=rwx,g=rx,o=rx
umask 027              # set it for this shell and what it starts
```

`umask 027` typed at the prompt is gone when the shell ends. To make it the default, put the line where the shell reads it at start:

| For | Put `umask 027` in |
|---|---|
| one user | that user's `~/.bashrc` (read by login shells through `~/.bash_profile`) |
| all users | a new file such as `/etc/profile.d/umask.sh` |

```bash
echo 'umask 027' | sudo tee -a /home/poplar/.bashrc
sudo -iu poplar bash -c 'umask; touch t; ls -l t; rm t'     # test in a login shell
```

`/etc/login.defs` also has a `UMASK` line, which sets the value at login for all users. Not verified on a real machine: which of the two is the standard place on RHEL 10 and which one wins when both are set; check this with `man login.defs` and `grep -r umask /etc/profile /etc/bashrc /etc/profile.d/`. A line in the user's own `~/.bashrc` runs last, so it decides for that user.

The umask only affects files created afterwards. It never changes existing files, and it cannot add permissions: a program that asks for mode 600 gets 600.

## Exam traps

| Symptom | Cause | Fix |
|---|---|---|
| Still asked for a password | `authorized_keys` or `~/.ssh` has the wrong owner or is group-writable | `chown`, `chmod 700 ~/.ssh`, `chmod 600 ~/.ssh/authorized_keys` |
| Key installed by root, still refused | Files belong to root, or have the wrong SELinux type | `chown -R user:user ~user/.ssh`, `restorecon -R ~user/.ssh` |
| Key works for you, task fails | Key created for the wrong user (root instead of the named one) | Create it as that user: `sudo -iu user ssh-keygen ...` |
| "UNPROTECTED PRIVATE KEY FILE" | Private key readable by others | `chmod 600` on the private key |
| umask is right in your shell, wrong after login | Set by hand, not in a start file | Put it in `~/.bashrc` or `/etc/profile.d/` |

- `ssh-copy-id` copies the public key. Never copy `id_ed25519` (the private key) to the server.
- The first login asks to accept the host key. Answer `yes` once, or the task's test may hang on that question.

## Find it on the system

- `man ssh-keygen` (`-t`, `-N`, `-f`), `man ssh-copy-id`
- `man sshd`: the section "AUTHORIZED_KEYS FILE FORMAT" and, under FILES, the required permissions
- `man sshd_config` for every server setting, `man ssh_config` for the client
- `help umask` (it is a shell builtin, so `man umask` shows the system call) and `man login.defs`

## Try it

On `cp1`. This creates a key in a directory of its own and does not change who can log in.

```bash
mkdir -m 700 ~/try-ssh
ssh-keygen -t ed25519 -N '' -f ~/try-ssh/id_try -C try-key
ls -l ~/try-ssh; cat ~/try-ssh/id_try.pub
ssh-keygen -l -f ~/try-ssh/id_try.pub          # fingerprint and type
ssh -v w1 true 2>&1 | grep -i -E 'offering|accepted'    # the lab key being offered and accepted
ssh w1 'ls -ld ~ ~/.ssh ~/.ssh/authorized_keys; ls -Z ~/.ssh/authorized_keys'
rm -r ~/try-ssh

umask; umask -S
( umask 027; mkdir /tmp/try-umask; touch /tmp/try-umask/f; ls -ld /tmp/try-umask /tmp/try-umask/f; rm -r /tmp/try-umask )
umask                                           # unchanged: the brackets were a subshell
```

Then do the tasks for this topic.
