---
id: sh-scripts-01
title: Write a script that tests each of its arguments
domain: scripts
competency: sh-scripts
host: cp1
minutes: 15
difficulty: 2
kind: build
snapshot: false
---

## Task

On `cp1`, write the script `/opt/rhcsa/sh-scripts-01/deneb.sh`. It must be executable and run with `bash`. It takes one or more paths as arguments and reports what each one is.

- Called without arguments, it prints the line `Usage: deneb.sh PATH...` to **standard error**, prints nothing to standard output, and exits with code **2**.
- For each argument, in the order given, it prints exactly one line to standard output:
  - `<path> is a directory` when the path is a directory,
  - `<path> is a file with <N> lines` when it is a regular file, where `<N>` is the number of lines in it,
  - `<path> does not exist` in every other case.
- It exits with code **1** when at least one argument did not exist, otherwise with code **0**.
- A path can contain a space.

Example, with files you can test with in `/opt/rhcsa/sh-scripts-01/data`:

```text
$ ./deneb.sh data/stars.txt data/charts data/nowhere
data/stars.txt is a file with 7 lines
data/charts is a directory
data/nowhere does not exist
$ echo $?
1
```

## Hints

### Hint 1

`$#` is the number of arguments and `"$@"` is all of them, each kept as one word. `for p in "$@"; do ... done` walks through them. `[ -d "$p" ]` tests for a directory and `[ -f "$p" ]` for a regular file.

### Hint 2

`$(command)` puts the output of a command into a variable. `wc -l file` prints the number and the file name; `wc -l < file` prints only the number.

### Hint 3

`echo "text" >&2` writes to standard error. Keep a variable such as `rc=0`, set it to 1 when a path is missing, and finish with `exit "$rc"`. Quote every `"$p"` or a path with a space breaks into two.

## Checks

- deneb.sh exists and the lab user can execute it
- Without arguments it prints a usage line on standard error only and exits with 2
- A regular file is reported with its number of lines
- Several arguments give one line each in the order given, and a missing path gives exit code 1
- The exit code is 0 when every argument exists
- A path that contains a space is handled as one argument

## Solution

Create `/opt/rhcsa/sh-scripts-01/deneb.sh` with this content:

```bash
#!/bin/bash
if [ "$#" -eq 0 ]; then
  echo "Usage: deneb.sh PATH..." >&2
  exit 2
fi

rc=0
for p in "$@"; do
  if [ -d "$p" ]; then
    echo "$p is a directory"
  elif [ -f "$p" ]; then
    n=$(wc -l < "$p")
    echo "$p is a file with $n lines"
  else
    echo "$p does not exist"
    rc=1
  fi
done
exit "$rc"
```

```bash
chmod +x /opt/rhcsa/sh-scripts-01/deneb.sh
cd /opt/rhcsa/sh-scripts-01
./deneb.sh; echo $?
./deneb.sh data/stars.txt data/charts data/nowhere "data/north pole.txt"; echo $?
```

Why it works: the first line tells the kernel which interpreter runs the file, and the execute bit lets you start it by its path. `[ ... ]` is the `test` command: `if` runs the branch when it exits with 0. `-d` and `-f` are file tests, `-eq` compares numbers (`man test` or `help test` lists them all). `"$@"` in double quotes expands to the arguments exactly as they were passed, so `data/north pole.txt` stays one item; without the quotes the loop would see two. `$(wc -l < "$p")` captures the output of a command, and feeding the file through `<` keeps the file name out of that output. The exit code is the script's answer to whoever called it: 0 means success, and a script that ends without `exit` returns the code of its last command, which is why the result is collected in `rc` and returned at the end.
