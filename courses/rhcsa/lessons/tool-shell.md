---
id: tool-shell
title: Shell, redirection, grep and the system documentation
domain: tools
competency: tool-shell
order: 1
minutes: 25
---

## The idea

The shell (`bash`) reads a line, splits it into words at the spaces, and runs the first word as a command. The other words are **options** (`-l`, `--all`) and **arguments** (file names, values): `ls -l /etc`. Short options can be combined (`ls -la`). Because spaces split words, quote any value that holds a space or a special character. Single quotes keep the text exactly as written. Double quotes still expand `$variable` and `$(command)`.

The prompt ends in `$` for an ordinary user and in `#` for root. Tab completes names, `Ctrl+r` searches earlier commands.

Every process has three streams: standard input (number 0), standard output (1) and standard error (2). Redirection connects a stream to a file. A pipe connects the output of one command to the input of the next.

## Redirect input and output

```bash
ls /etc > list.txt                 # output to a file, replacing its content
ls /etc >> list.txt                # append instead
ls /nope 2> err.txt                # only the error messages
ls /etc /nope > out.txt 2> err.txt # each stream to its own file
ls /etc /nope > all.txt 2>&1       # both to one file ("2 goes where 1 goes")
ls /etc /nope &> all.txt           # bash short form of the line above
find / -name '*.repo' 2> /dev/null # throw the errors away
sort < names.txt                   # input from a file
ls /etc | wc -l                    # pipe: count the entries
echo "10.0.0.5 db" | sudo tee -a /etc/hosts
```

`2>&1` must come after `> all.txt`, because redirections are read from left to right. `sudo echo text > /etc/file` fails: your own shell opens the file before `sudo` starts, so use `sudo tee` (`-a` appends).

## Search text with grep

`grep PATTERN FILE` prints the lines that match. The pattern is a **regular expression**: a description of text, not a file wildcard.

| Option | Effect |
|---|---|
| `-i` | ignore upper and lower case |
| `-v` | lines that do not match |
| `-c` | print the number of matching lines |
| `-n` | show line numbers |
| `-o` | print only the matched text |
| `-w` | match whole words |
| `-r`, `-l` | search a directory tree; print file names only |
| `-E` | extended regular expressions |
| `-A 2`, `-B 2` | also show 2 lines after or before |

| Pattern | Matches |
|---|---|
| `^root` | `root` at the start of a line |
| `bash$` | `bash` at the end of a line |
| `.` | any one character (`\.` is a real dot) |
| `[0-9]`, `[^0-9]` | one digit; one character that is not a digit |
| `a*` | zero or more `a` |
| `a+`, `a?`, `a{2,4}` | one or more, zero or one, two to four (with `-E`) |

```bash
grep -i error app.log
grep -v '^#' /etc/ssh/sshd_config            # no comment lines
grep -vE '^(#|$)' /etc/ssh/sshd_config       # no comments, no empty lines
grep -E 'ERROR|CRITICAL' app.log             # either word
grep -rn PermitRootLogin /etc/ssh
grep -oE '[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+' app.log | sort -u
```

Always put the pattern in single quotes, so the shell does not touch `$`, `*` or the "or" bar.

## Log in, switch user, reach another machine

```bash
ssh w1                    # log in on w1 with your current user name
ssh student@w1 hostname # run one command there and come back
ssh -p 2222 ada@server    # another port and user
exit                      # leave the remote shell (or Ctrl+d)

su - ada                  # become ada; asks for ada's password
sudo -i                   # root login shell; asks for your own password
sudo -u ada whoami        # one command as ada
whoami; id                # who am I now
```

`su -` with the dash starts a full login: the user's home directory, `PATH` and environment. Plain `su` keeps yours, which is a classic cause of "command not found" for tools in `/usr/sbin`. `su` asks for the password of the target user, `sudo` for your own. In the lab `root` has no password, so `su -` cannot work there: use `sudo -i`.

A machine in the multi-user target has no graphical desktop. On its console you log in at the text prompt, and `Ctrl+Alt+F2` to `F6` switch between several text consoles.
## Read the documentation

```bash
man tar                   # /word searches, n is next match, q quits
man 5 passwd              # section 5: the file /etc/passwd, not the command
man -k partition          # search titles and descriptions (same as apropos)
sudo mandb                # build the index when man -k finds nothing
man -w 5 passwd           # path of the page file
tar --help                # short option list
help test                 # for shell built-ins such as test, if, for, read
info coreutils            # GNU manuals; u goes up, q quits
ls /usr/share/doc         # one directory per package
grep -rl maxpoll /usr/share/doc
```

Manual sections worth knowing: 1 is user commands, 5 is file formats, 8 is administration commands. Most man pages end with an EXAMPLES section: jump to it with `/EXAMPLES`. The `info` command is not on the lab's package list and may be missing; check with `command -v info`.

## Exam traps

- `>` empties the file first. Use `>>` when the task says "append".
- `cmd 2>&1 > file` sends errors to the screen. The order is `> file 2>&1`.
- `grep` is case sensitive and matches part of a word. Read whether the task wants `-i` or `-w`.
- `grep 'a|b'` without `-E` looks for the literal text `a|b`.
- `*` in a regular expression repeats the character before it. "Anything" is `.*`.
- `man passwd` shows the command. The file format needs `man 5 passwd`.
## Find it on the system

- `man bash`, section REDIRECTION (search with `/^REDIRECTION`), and QUOTING.
- `man grep`, section REGULAR EXPRESSIONS. `man 7 regex` has the full rules.
- `man ssh`, `man su`, `man sudo`.
- `man man` for the section numbers, `man -k` for everything else.

## Try it

On `cp1`, as `student`:

```bash
mkdir ~/try-shell && cd ~/try-shell
ls /etc/hostname /etc/try-nothing > out.txt 2> err.txt
cat out.txt; cat err.txt
grep -c 'nologin$' /etc/passwd
grep -vE '^(#|$)' /etc/chrony.conf
ssh w1 hostname
sudo -i whoami
man -k chrony || sudo mandb
man -w 5 passwd
ls /usr/share/doc | head
cd ~ && rm -r ~/try-shell
```

Then do the tasks for this topic.
