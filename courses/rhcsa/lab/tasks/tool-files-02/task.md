---
id: tool-files-02
title: Hard links, symbolic links and rwx permissions
domain: tools
competency: tool-files
host: cp1
minutes: 8
difficulty: 1
kind: build
snapshot: false
---

## Task

Work on `cp1` in `/opt/rhcsa/tool-files-02/`. It holds the file `sirius.txt` and the directory `procyon` with the script `procyon/scan.sh`. You own all of them, so `sudo` is not needed.

1. Create `sirius-hard.txt` in the same directory as a **hard link** to `sirius.txt`.
2. Create `procyon-current` in the same directory as a **symbolic link** to the directory `procyon`.
3. Set the permissions of `sirius.txt`: the owner can read and write, the group can read, others have no access.
4. Set the permissions of the directory `procyon`: the owner has full access, the group can list it and enter it but not create files in it, others have no access.
5. Set the permissions of `procyon/scan.sh`: the owner can read, write and execute, the group can read and execute, others can only read.

## Hints

### Hint 1

`ln <existing> <new>` makes a hard link, `ln -s <target> <new>` makes a symbolic link. `ls -li` shows the inode number in the first column and the link count after the permissions.

### Hint 2

Permissions are three groups of `rwx`: user (owner), group, others. As numbers, r is 4, w is 2, x is 1, added up per group. "Read and write, read, nothing" is 6, 4, 0.

### Hint 3

On a directory, `r` lists the names, `x` lets you enter it and reach the files, `w` lets you create and delete entries. `chmod 750 <dir>` or `chmod u=rwx,g=rx,o= <dir>`.

## Checks

- sirius-hard.txt is a hard link to sirius.txt
- procyon-current is a symbolic link to the procyon directory
- sirius.txt has mode rw-r-----
- The procyon directory has mode rwxr-x---
- procyon/scan.sh has mode rwxr-xr--

## Solution

```bash
cd /opt/rhcsa/tool-files-02
ln sirius.txt sirius-hard.txt
ln -s /opt/rhcsa/tool-files-02/procyon procyon-current
chmod 640 sirius.txt
chmod 750 procyon
chmod 754 procyon/scan.sh
ls -li . procyon
```

Why it works: a hard link is a second name for the same inode, so both names show the same inode number, the link count becomes 2, and the data stays until the last name is removed. Because it is the same inode, a permission change through one name shows through the other. A symbolic link is a small file that stores a path; it can point at a directory or across file systems, and it breaks when the target is moved. An absolute target keeps working when the link itself is moved; a relative target is read from the directory the link is in. `chmod` takes numbers (one digit each for user, group, others) or symbols such as `u=rw,g=r,o=`. The symbolic form with `=` sets exactly what you write, while `+` and `-` only add or remove, which matters here because the files started with other permissions.
