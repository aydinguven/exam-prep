---
id: qa-04
title: Matching lines of a file and files of one owner
domain: tools
competency: tool-shell
host: cp1
minutes: 8
difficulty: 1
kind: build
snapshot: false
---

## Task

On `cp1`, in `/opt/rhcsa/qa-04`:

1. The file `/opt/rhcsa/qa-04/tigris.txt` contains every line of `/opt/rhcsa/qa-04/shipments.log` that contains `tigris` in any mix of upper and lower case. The lines are in their original order. The file contains no other line.
2. The directory `/opt/rhcsa/qa-04/found` contains a copy of every regular file below `/opt/rhcsa/qa-04/data` that is owned by the user `amur`. It contains no other file. The copies are owned by `amur` too.

`shipments.log` and `data` stay as they are.

## Hints

### Hint 1

`grep` prints the lines that match and has an option to ignore case; `>` sends what a command prints into a file.

### Hint 2

`find` selects by owner with `-user` and by kind with `-type`. `-exec <command> {} \;` runs a command for each result, with `{}` replaced by the path.

### Hint 3

A copy belongs to whoever makes it, unless root copies with the option that preserves owner, mode and times: `man cp`, search for "preserve".

## Checks

- tigris.txt holds exactly the lines of shipments.log that contain tigris in any case
- found holds a copy of every regular file below data that is owned by amur
- found holds no other file and the copies are owned by amur

## Solution

```bash
cd /opt/rhcsa/qa-04
grep -i tigris shipments.log > tigris.txt
wc -l tigris.txt

sudo mkdir found
sudo find data -type f -user amur -exec cp -p {} found/ \;
ls -l found
```

Why it works: `grep -i` matches without regard to case and prints matching lines in the order it reads them; the shell writes them to the file after `>`. `find` walks the whole tree below `data`; `-type f` leaves out the directory that also belongs to `amur`, and `-user amur` looks at the owner only, so the file that merely has the group `amur` is not selected. `cp -p` run by root keeps owner, group, mode and time stamps, which a copy made by another user could not do.
