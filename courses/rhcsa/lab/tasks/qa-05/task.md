---
id: qa-05
title: Compressed archive, links and a file mode
domain: tools
competency: tool-files
host: cp1
minutes: 7
difficulty: 1
kind: build
snapshot: false
---

## Task

On `cp1`, the directory `/opt/rhcsa/qa-05/volga` exists. Everything in `/opt/rhcsa/qa-05` belongs to you.

1. `/opt/rhcsa/qa-05/volga.tar.bz2` is a tar archive compressed with bzip2 that contains the whole directory `volga`.
2. `/opt/rhcsa/qa-05/volga-current` is a symbolic link to the directory `/opt/rhcsa/qa-05/volga/release-2`.
3. `/opt/rhcsa/qa-05/volga-notes` is a hard link to the file `/opt/rhcsa/qa-05/volga/notes.txt`.
4. On `/opt/rhcsa/qa-05/volga/run.sh` the owner may read, write and execute, the group may read and execute, and others have no access.

## Hints

### Hint 1

`tar` creates with `-c`, names the archive with `-f`, and has one letter per compressor: `-z` gzip, `-j` bzip2, `-J` xz. `tar -tf <archive>` lists the content.

### Hint 2

`ln <target> <name>` makes a hard link, `ln -s <target> <name>` a symbolic link. A hard link is a second name for the same file: `ls -li` shows the same inode number for both.

### Hint 3

Read 4, write 2, execute 1: add them per owner, group and others and give the three digits to `chmod`.

## Checks

- volga.tar.bz2 is a bzip2 compressed tar archive of the directory volga
- volga-current is a symbolic link to the directory release-2
- volga-notes is a hard link to volga/notes.txt
- volga/run.sh has mode 750

## Solution

```bash
cd /opt/rhcsa/qa-05
tar -cjf volga.tar.bz2 volga
tar -tjf volga.tar.bz2 | head
ln -s /opt/rhcsa/qa-05/volga/release-2 volga-current
ln volga/notes.txt volga-notes
chmod 750 volga/run.sh
ls -li volga-current volga-notes volga/notes.txt volga/run.sh
```

Why it works: `tar -c` packs a directory tree into one stream and `-j` passes it through bzip2; the extension is only a name, the option decides the format. A symbolic link is a small file that holds a path and may point to a directory; a hard link is another directory entry for the same inode, so it only works for files on the same file system and survives the removal of the first name. 750 is 4+2+1 for the owner, 4+1 for the group and nothing for others.
