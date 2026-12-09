---
id: sh-scripts
title: Conditions, loops, arguments and command output in scripts
domain: scripts
competency: sh-scripts
order: 1
minutes: 30
---

## The idea

A shell script is a text file with the commands you would type, run from top to bottom by `bash`. Three things turn a list of commands into a program: **arguments** (what the caller passes in), **conditions** (do this only if that is true) and **loops** (do this for every item).

Everything hangs on the **exit code**. Each command ends with a number: 0 means success, anything else means failure. `if` and `while` do not look at text, they run a command and look at its exit code. `$?` holds the exit code of the last command.

## The frame of every script

```bash
#!/bin/bash
# what this script does
echo "Hello from $0"
exit 0
```

```bash
chmod +x hello.sh      # allow running it
./hello.sh             # run it by path
bash -x hello.sh       # run it and print each command first (debugging)
```

The first line (the "shebang") names the interpreter and must be line 1 with no space before `#!`. A script in the current directory is started with `./name`, because the current directory is not in `PATH`.

## Arguments and variables

| Variable | Holds |
|---|---|
| `$1`, `$2`, ... | first, second argument |
| `$0` | the name the script was called with |
| `$#` | the number of arguments |
| `"$@"` | all arguments, each as its own word |
| `$?` | exit code of the last command |

```bash
name="$1"              # no spaces around =
count=5
echo "User $name, count $count, file ${name}.txt"
```

Put double quotes around every `$variable`. Without them, a value with a space becomes two words and an empty value disappears, which breaks `[ ]` with "unary operator expected".

## Conditions

`[` is a command (another name for `test`). It needs a space after `[` and before `]`.

```bash
if [ "$#" -lt 1 ]; then
  echo "Usage: $0 FILE" >&2      # error messages go to standard error
  exit 2
fi

if [ -f "$1" ]; then
  echo "$1 is a file"
elif [ -d "$1" ]; then
  echo "$1 is a directory"
else
  echo "$1 does not exist"
fi
```

| Test | True when |
|---|---|
| `-f path`, `-d path`, `-e path` | regular file; directory; exists at all |
| `-r`, `-w`, `-x path` | you may read, write, execute it |
| `-s path` | file exists and is not empty |
| `-z "$s"`, `-n "$s"` | string is empty; is not empty |
| `"$a" = "$b"`, `"$a" != "$b"` | strings are equal; differ |
| `-eq -ne -lt -le -gt -ge` | number comparisons |
| `! test` | the opposite |

Use `=` for text and `-eq` for numbers. Combine tests with `&&` and `||` between two brackets: `[ -f "$f" ] && [ -r "$f" ]`.

Any command can be the condition, because only its exit code counts:

```bash
if grep -q '^ada:' /etc/passwd; then echo "ada exists"; fi
if ! systemctl is-active --quiet chronyd; then echo "chronyd is down"; fi
mkdir /srv/data && echo created || echo failed
```

## Loops

```bash
for arg in "$@"; do              # every argument
  echo "argument: $arg"
done

for f in /etc/*.conf; do         # every file that matches
  echo "$f has $(wc -l < "$f") lines"
done

for i in $(seq 1 5); do echo "round $i"; done

while read -r line; do           # every line of a file
  echo "line: $line"
done < /etc/hostname
```

`for user in $(cat list.txt)` also works when the items contain no spaces, and is the form most people remember. `while read -r` reads whole lines and is the safe choice.

## Use the output of commands

`$(command)` runs the command and puts its output in that place.

```bash
today=$(date +%F)                          # 2026-12-09
users=$(wc -l < /etc/passwd)               # a number only, no file name
shell=$(getent passwd root | cut -d: -f7)  # field 7 of a line split at :
echo "$today: $users accounts, root uses $shell"

total=$((users + 10))                      # arithmetic with whole numbers
```

Small tools for picking output apart: `cut -d: -f1` (a field), `awk '{print $2}'` (a column split at spaces), `head -n 1`, `tail -n 1`, `wc -l`, `sort`, `uniq -c`, `tr`. To decide by output, compare it: `if [ "$(id -u)" -ne 0 ]; then echo "run as root" >&2; exit 1; fi`.

## Exam traps

- `[ $# -eq 0]` and `[$# -eq 0 ]` are syntax errors: the brackets need spaces.
- `x = 5` runs a command named `x`. Assignment is `x=5`.
- `if [ "$a" -eq "$b" ]` with text gives "integer expression expected". Text is compared with `=`.
- `$@` without quotes splits arguments at spaces. Always `"$@"`.
- A missing `then`, `fi`, `do` or `done` is reported at the end of the file, far from the mistake. Run `bash -n script.sh` to check the syntax without running anything.
- The script must be executable and often in a given path. `chmod +x`, then start it the way the task says.
- Usage and error messages belong on standard error (`>&2`), and the exit code must be the one the task names.- Test with no arguments, with a wrong argument and with a name that has a space.

## Find it on the system

- `help test` lists every file, string and number test. `man test` shows the same.
- `help if`, `help for`, `help while`, `help read`, `help exit`.
- `man bash`: search `/^SHELL GRAMMAR` for the constructs, `/Special Parameters` for `$#`, `$@` and `$?`, `/Command Substitution` and `/Arithmetic Expansion`.
## Try it

On `cp1`, as `student`:

```bash
mkdir ~/try-scripts && cd ~/try-scripts
cat > try-kind.sh <<'EOF'
#!/bin/bash
if [ "$#" -eq 0 ]; then
  echo "Usage: $0 PATH..." >&2
  exit 2
fi
for p in "$@"; do
  if [ -d "$p" ]; then
    echo "$p: directory with $(ls "$p" | wc -l) entries"
  elif [ -f "$p" ]; then
    echo "$p: file with $(wc -l < "$p") lines"
  else
    echo "$p: missing"
  fi
done
EOF
chmod +x try-kind.sh
bash -n try-kind.sh
./try-kind.sh; echo "exit code $?"
./try-kind.sh /etc /etc/hostname /try-nowhere "/tmp/try a b"
bash -x ./try-kind.sh /etc/hostname
cd ~ && rm -r ~/try-scripts
```

Then do the tasks for this topic.
