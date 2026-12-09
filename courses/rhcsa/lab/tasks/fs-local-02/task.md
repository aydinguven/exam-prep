---
id: fs-local-02
title: Find and correct a file permission problem
domain: filesystems
competency: fs-local
host: cp1
minutes: 10
difficulty: 3
kind: troubleshoot
snapshot: false
docs:
  - label: Managing file systems
    url: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/html/managing_file_systems/index
---

## Task

On `cp1` the user `aspen` is a member of the group `aspen_staff`. The directory tree `/opt/rhcsa/fs-local-02/aspen` belongs to that team, but `aspen` reports two problems:

- `cat /opt/rhcsa/fs-local-02/aspen/docs/notes.txt` says "Permission denied".
- Creating a file in `/opt/rhcsa/fs-local-02/aspen/inbox` says "Permission denied".

Find the causes and correct them so that members of `aspen_staff` can read `docs/notes.txt` and can create and delete files in `inbox`.

Rules:

1. Every existing file and directory in the tree stays owned by the user `root`.
2. Users outside the group get no access: nothing in the tree may have any permission for "others".
3. Do not change the group memberships of `aspen`.

Test as the user: `sudo -u aspen cat /opt/rhcsa/fs-local-02/aspen/docs/notes.txt`.

## Hints

### Hint 1

Look at every directory on the way to the file, not only at the file: `namei -l /opt/rhcsa/fs-local-02/aspen/docs/notes.txt` prints owner, group and mode of each step.

### Hint 2

To open a file you need `x` (search) on every directory above it; `r` on a directory only lets you list names. To create or delete a file you need `w` and `x` on the directory that holds it.

### Hint 3

Group permissions only help if the object belongs to the right group. Compare the group of `inbox` with the group of the directories next to it; `chgrp` changes it.

## Checks

- aspen can read /opt/rhcsa/fs-local-02/aspen/docs/notes.txt
- aspen can create and delete a file in /opt/rhcsa/fs-local-02/aspen/inbox
- Nothing in the tree has permissions for others
- The existing files and directories are still owned by root
- aspen is still a member of aspen and aspen_staff only

## Solution

```bash
namei -l /opt/rhcsa/fs-local-02/aspen/docs/notes.txt     # docs is drwxr----- : the group may not search it
ls -ld /opt/rhcsa/fs-local-02/aspen/inbox                # group root instead of aspen_staff
sudo chmod g+x /opt/rhcsa/fs-local-02/aspen/docs
sudo chgrp aspen_staff /opt/rhcsa/fs-local-02/aspen/inbox
sudo -u aspen cat /opt/rhcsa/fs-local-02/aspen/docs/notes.txt
sudo -u aspen touch /opt/rhcsa/fs-local-02/aspen/inbox/test && sudo -u aspen rm /opt/rhcsa/fs-local-02/aspen/inbox/test
```

Why it works: the kernel checks one class only, in the order owner, group, others, and it checks every directory of the path. `docs` had mode 740: the group could list it (`r`) but not enter it (`x`), so the readable file inside could not be reached. `inbox` had mode 770, which is right, but its group was `root`, so `aspen` fell into "others", who have nothing. Giving the directory to `aspen_staff` fixes it without opening anything to other users, which `chmod 777` or changing the owner would not.
