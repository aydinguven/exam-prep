---
id: tool-files-01
title: Create and unpack tar archives with gzip and bzip2
domain: tools
competency: tool-files
host: cp1
minutes: 8
difficulty: 1
kind: build
snapshot: false
---

## Task

Work on `cp1` in `/opt/rhcsa/tool-files-01/`. It holds a directory `lyra` and an archive `draco.tar.gz`. Leave both in place.

1. Create `/opt/rhcsa/tool-files-01/lyra.tar.gz`: a **gzip**-compressed tar archive of the whole `lyra` directory. The paths inside the archive must start with `lyra/` (for example `lyra/catalog/stars.txt`), not with `/opt` or `opt`.
2. Create `/opt/rhcsa/tool-files-01/lyra-logs.tar.bz2`: a **bzip2**-compressed tar archive that holds only the directory `lyra/logs`. The paths inside must start with `lyra/logs/`.
3. Unpack `draco.tar.gz` into a new directory `/opt/rhcsa/tool-files-01/restore`, so that `/opt/rhcsa/tool-files-01/restore/draco/chart.txt` exists.

## Hints

### Hint 1

`tar` needs one action (`-c` create, `-x` extract, `-t` list), `-f <archive>`, and for a new archive a compression letter: `-z` for gzip, `-j` for bzip2.

### Hint 2

The paths stored in an archive are the paths you type. Change to `/opt/rhcsa/tool-files-01` first (or use `-C <directory>`) and name `lyra`, and the archive holds `lyra/...`.

### Hint 3

`tar -xf <archive> -C <directory>` unpacks into another directory, which must exist. `tar -tf <archive>` lists the contents so you can check your work.

## Checks

- lyra.tar.gz is a gzip-compressed tar archive
- lyra.tar.gz holds every file of the lyra directory with paths that start with lyra/
- lyra-logs.tar.bz2 is a bzip2-compressed tar archive
- lyra-logs.tar.bz2 holds only the files of lyra/logs with paths that start with lyra/logs/
- draco.tar.gz is unpacked below /opt/rhcsa/tool-files-01/restore
- The lyra directory and draco.tar.gz are still in place

## Solution

```bash
cd /opt/rhcsa/tool-files-01
tar -czf lyra.tar.gz lyra
tar -cjf lyra-logs.tar.bz2 lyra/logs
mkdir restore
tar -xzf draco.tar.gz -C restore
tar -tf lyra.tar.gz              # check: paths start with lyra/
tar -tf lyra-logs.tar.bz2
ls restore/draco
```

Why it works: `tar` only bundles files into one stream; the compression is a second step that `-z` (gzip) or `-j` (bzip2) adds, and `-J` would be xz. The file name ending is a habit for people, not something `tar` reads when it creates an archive, so `-czf name.tar.bz2` would produce a gzip file with a misleading name. When extracting or listing, `tar` recognises the compression by itself, so `tar -xf` and `tar -tf` work for all of them. `tar` stores paths as you gave them, relative to where you are: running it from the parent directory is what makes the archive unpack as `lyra/...` wherever it is extracted. `-C` changes directory before the action, which is how one archive is unpacked somewhere else without `cd`. Put `f` last in a group of letters because the archive name must follow it.
