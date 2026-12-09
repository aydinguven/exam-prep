---
id: tool-files-03
title: Find files by owner, size and age
domain: tools
competency: tool-files
host: cp1
minutes: 10
difficulty: 2
kind: build
snapshot: false
---

## Task

On `cp1` the directory tree `/opt/rhcsa/tool-files-03/topaz-mine` holds files of several owners, sizes and ages. Consider regular files only, in the whole tree including subdirectories. Do not change anything inside the tree.

1. Copy every file that is owned by the user `topaz` into the new directory `/opt/rhcsa/tool-files-03/topaz-copy`, directly into it without subdirectories. Each copy must keep the owner, the permissions and the modification time of the original.
2. Write the absolute paths of all files that are **larger than 500 KiB** to `/opt/rhcsa/tool-files-03/topaz-large.txt`, one path per line.
3. Write the absolute paths of all files that were last modified **more than 90 days ago** to `/opt/rhcsa/tool-files-03/topaz-old.txt`, one path per line.

The order of the lines does not matter.

## Hints

### Hint 1

`find <directory> <tests> <action>` walks a tree. The tests you need are `-type`, `-user`, `-size` and `-mtime`; `man find` explains the `+` and `-` in front of the numbers.

### Hint 2

`-size +500k` means "more than 500 units of 1 KiB". Do not write `+1M` for something like "more than half a MiB": sizes are rounded up to whole units before the comparison. `-mtime +90` means "more than 90 days ago". Give `find` the absolute path of the tree and it prints absolute paths.

### Hint 3

`-exec <command> {} \;` runs a command for each file found, with `{}` replaced by the path. `cp -p` keeps mode, owner and timestamps; keeping the owner needs root.

## Checks

- topaz-copy holds exactly the files owned by topaz
- The copies kept owner, permissions and modification time
- topaz-large.txt lists exactly the files larger than 500 KiB
- topaz-old.txt lists exactly the files modified more than 90 days ago

## Solution

```bash
cd /opt/rhcsa/tool-files-03
T=/opt/rhcsa/tool-files-03/topaz-mine
sudo mkdir topaz-copy
sudo find "$T" -type f -user topaz -exec cp -p {} /opt/rhcsa/tool-files-03/topaz-copy/ \;
sudo find "$T" -type f -size +500k > topaz-large.txt
sudo find "$T" -type f -mtime +90 > topaz-old.txt
ls -l topaz-copy; cat topaz-large.txt topaz-old.txt
```

Why it works: `find` combines its tests with a logical "and", so `-type f -user topaz` matches regular files of that owner at any depth. `-exec ... {} \;` runs `cp` once per match; `cp -p` (or `cp -a`) preserves mode, owner and timestamps, and only root may create files owned by somebody else, hence `sudo`. The redirection `>` is done by your own shell, which may write in `/opt/rhcsa/tool-files-03`; `sudo` in front of `find` only makes sure every subdirectory can be read. `-size +500k` compares in units of 1 KiB and `-mtime +90` in whole days, both strictly greater. The result files are outside the tree that is searched, so they do not list themselves.

Not verified on a real machine: that the lab user may write the two list files without `sudo` (setup gives that user the directory `/opt/rhcsa/tool-files-03`, but not the tree below it). If not, use `... | sudo tee topaz-large.txt`.
