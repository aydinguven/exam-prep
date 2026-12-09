---
id: tool-files
title: Files, links, archives and permissions
domain: tools
competency: tool-files
order: 2
minutes: 25
---

## The idea

A file on Linux is an **inode** (the data plus owner, permissions and times) and one or more **names** in directories that point at it. That one fact explains links: a hard link is a second name for the same inode, a symbolic link is a small file that holds a path to another name.

Every file has one owner, one group and three sets of permissions: for the owner (`u`), for the group (`g`) and for everyone else (`o`). Each set is made of read (`r`), write (`w`) and execute (`x`).

An archive is many files packed into one. `tar` does the packing. `gzip` and `bzip2` only compress a single file, so the usual result is a compressed tar archive.

## Create and edit text files

```bash
touch notes.txt                    # empty file (or update its time)
echo "first line" > notes.txt      # one line
vim notes.txt
```

`vim` starts in command mode. The keys that get you through the exam:

| Keys | Effect |
|---|---|
| `i`, `o` | insert at the cursor; open a new line below |
| `Esc` | back to command mode |
| `:wq`, `:q!` | save and quit; quit without saving |
| `dd`, `yy`, `p` | delete a line, copy a line, paste |
| `u` | undo |
| `/text`, `n` | search, next match |
| `:%s/old/new/g` | replace in the whole file |

## Copy, move and delete

```bash
mkdir -p project/src/lib           # -p creates the parents too
cp notes.txt project/              # copy into a directory
cp -r project project.bak          # a directory needs -r
cp -a project /srv/                # -a also keeps owner, mode, times and links
mv notes.txt project/readme.txt    # move and rename in one step
rm project/readme.txt
rm -r project.bak                  # a directory with its content; there is no undo
```

## Hard and symbolic links

```bash
ln report.txt report-hard.txt      # hard link: second name, same inode
ln -s /srv/data current            # symbolic link named current
ls -li                             # inode number and link count
readlink current                   # where a symbolic link points
```

| | Hard link | Symbolic link |
|---|---|---|
| Points at | the inode | a path |
| To a directory | no | yes |
| Across file systems | no | yes |
| Target removed | data stays until the last name is gone | link is broken |

The order is always `ln [-s] TARGET LINKNAME`, the same as `cp`. A relative target of a symbolic link is read from the directory the link is in, not from where you ran `ln`. An absolute target avoids the question.

## Archive and compress

```bash
tar -cf etc.tar /etc               # create, no compression
tar -czf etc.tar.gz /etc           # gzip
tar -cjf etc.tar.bz2 /etc          # bzip2
tar -tf etc.tar.gz                 # list the content
tar -xf etc.tar.gz                 # extract here
tar -xf etc.tar.gz -C /tmp/restore # extract into an existing directory
tar -czf web.tar.gz -C /var www    # store paths as www/..., not var/www/...

gzip big.log                       # becomes big.log.gz, the original is gone
gunzip big.log.gz                  # back again (same as gzip -d)
bzip2 -k big.log                   # big.log.bz2, -k keeps the original
bunzip2 big.log.bz2
```

`c` creates, `x` extracts, `t` lists, `f` names the archive and must be the last letter of the group. `z` is gzip, `j` is bzip2, `J` is xz. When reading, `tar` detects the compression itself, so `-xf` and `-tf` work on every kind. `tar` stores paths as you typed them and removes a leading `/`.

## Permissions

```text
-rwxr-x---. 1 ada staff 512 Dec  9 10:00 scan.sh
```

The first character is the type (`-` file, `d` directory, `l` symbolic link). Then come three letters each for owner, group and others. The dot at the end says the file has an SELinux context.

| Letter | Number | On a file | On a directory |
|---|---|---|---|
| `r` | 4 | read the content | list the names |
| `w` | 2 | change the content | create, rename and delete entries |
| `x` | 1 | run it as a program | enter it and reach what is inside |

Add the numbers per set: `rwx` is 7, `r-x` is 5, `r--` is 4. So `750` means owner everything, group read and execute, others nothing.

```bash
chmod 640 notes.txt                # set exactly rw-r-----
chmod u=rw,g=r,o= notes.txt        # the same in symbols
chmod g+w,o-r notes.txt            # add or remove single bits
chmod +x scan.sh                   # execute for everyone
chmod -R g+rX project              # capital X: x only for directories
sudo chown ada notes.txt           # new owner
sudo chown ada:staff notes.txt     # owner and group
sudo chgrp -R staff project        # group only, whole tree
ls -ld project                     # -d shows the directory itself
```

Linux checks only one set: the owner's if you are the owner, else the group's if you are in the group, else others'. Deleting a file needs `w` and `x` on its directory, not on the file.

## Exam traps

- `tar -czf out.tar.bz2` produces a gzip file with a misleading name. The letter decides, not the name.
- Archive name first, then what to pack: `tar -czf archive.tar.gz dir`. Swapping them overwrites your data with an archive.
- The `-C` directory must exist before extracting.
- `chmod 75 file` means `075`. Always write three digits.
- `chmod -R 644` on a tree removes `x` from the directories and locks you out. Use `X`.
- `ln -s` with a relative target created from another directory gives a broken link. Test with `ls -l` and `cat`.

## Find it on the system

- `man tar` (search `/^EXAMPLES`), `tar --help`, `man gzip`, `man bzip2`.
- `man chmod`, `man chown`, `man ln`, `man cp`.
- `vimtutor`, and `:help` inside `vim`.

## Try it

On `cp1`, as `student`:

```bash
mkdir -p ~/try-files/box && cd ~/try-files
echo hello > box/a.txt
ln box/a.txt a-hard.txt
ln -s box box-link
ls -li . box
chmod 640 box/a.txt && chmod 750 box
ls -l a-hard.txt                   # same inode, so the mode changed here too
tar -czf box.tar.gz box
tar -cjf box.tar.bz2 box
tar -tf box.tar.bz2
mkdir out && tar -xf box.tar.gz -C out
cd ~ && rm -r ~/try-files
```

Then do the tasks for this topic.
