---
id: fs-nfs-03
title: Mount a user's NFS home directory on demand
domain: filesystems
competency: fs-nfs
host: cp1
minutes: 15
difficulty: 3
kind: build
snapshot: false
---

## Task

The user `larimar` (UID 4460) exists on `cp1` with the home directory `/rhome/larimar`, but that directory is not on `cp1`: the file server `w2` exports it over NFS as `w2:/rhome/larimar`.

1. On `cp1`, `/rhome/larimar` must be mounted from `w2:/rhome/larimar` **automatically when it is accessed**, and not before.
2. The mount must be **read-write**: `larimar` can create files in the home directory.
3. This must also work after a reboot.

Do not add the share to `/etc/fstab`, and do not change the user account.

## Hints

### Hint 1

Mounting on access is the job of the automounter, the `autofs` service. It needs two things: an entry in the master map that says which directory it manages with which map file, and the map file itself. `man 5 auto.master` and `man 5 autofs` describe both; `/etc/auto.misc` is an example of a map.

### Hint 2

With an indirect map the automounter manages `/rhome` and each key in the map is a directory below it. Do not create `/rhome/larimar` yourself. Files in `/etc/auto.master.d/` must end in `.autofs`.

### Hint 3

Master map entry: `/rhome  /etc/auto.<name>`. Map line: `larimar  -rw  w2:/rhome/larimar`. Then `sudo systemctl enable --now autofs` (or `restart` if it was running). Test as the user: `sudo -i -u larimar`, then `pwd` and `touch test`.

## Checks

- autofs is enabled and running
- The user larimar can reach the home directory /rhome/larimar and write to it
- /rhome/larimar is a read-write NFS mount of w2:/rhome/larimar
- The mount is made on demand by the automounter
- The share is not in /etc/fstab

## Solution

```bash
showmount -e w2
getent passwd larimar                   # home: /rhome/larimar
echo '/rhome /etc/auto.larimar' | sudo tee /etc/auto.master.d/larimar.autofs
echo 'larimar -rw w2:/rhome/larimar' | sudo tee /etc/auto.larimar
sudo systemctl enable --now autofs
sudo systemctl restart autofs           # needed if it was already running
ls /rhome                               # empty
sudo -i -u larimar sh -c 'pwd; touch ~/proof && ls -l ~/proof && rm ~/proof'
findmnt /rhome/larimar
```

For every user of that server in one line, the map can use a wildcard: `* -rw w2:/rhome/&` (the `&` is replaced by the key).

Why it works: the automounter mounts a small placeholder file system on `/rhome`. When a process looks up `larimar` there, for example the login shell changing to the home directory, `autofs` finds the key in the map, mounts `w2:/rhome/larimar` behind it and lets the process continue; after some idle minutes it unmounts the share again. Nothing is mounted at boot, so the machine starts even when the file server is down, which is the reason home directories are done this way and not through `/etc/fstab`. The files on the server belong to UID 4460, and NFS compares numbers, so the user must have the same UID on both machines. The master map is only read when the service starts, so a change there needs a restart, and `enable` makes it all return after a reboot.

Not verified on a real machine: that `/etc/auto.master` on the RHEL 10 family still contains the line `+dir:/etc/auto.master.d`, which makes the drop-in directory work (if it is missing, put the entry `/rhome /etc/auto.larimar` in `/etc/auto.master` itself); that the automounter may create `/rhome` itself under SELinux; and whether a login of `larimar` over ssh or on the console additionally needs the SELinux Boolean `use_nfs_home_dirs` (`sudo setsebool -P use_nfs_home_dirs on`). The checks run the user's commands from a root shell and do not depend on that Boolean.
