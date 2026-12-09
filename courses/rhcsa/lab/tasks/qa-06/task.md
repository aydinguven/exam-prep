---
id: qa-06
title: Script that counts lines in log files
domain: scripts
competency: sh-scripts
host: cp1
minutes: 9
difficulty: 2
kind: build
snapshot: false
---

## Task

On `cp1`, the script `/usr/local/bin/ebro-count` exists and every user can run it.

1. It takes exactly one argument, a directory. For every file directly in that directory whose name ends in `.log`, in alphabetical order, it prints one line: the file name without the directory, one space, and the number of lines in the file. Subdirectories are not searched.
2. The last line of its output is `total`, one space, and the sum of all counted lines. The exit status is **0**.
3. Called with no argument or with more than one, it prints `Usage: ebro-count DIRECTORY` to standard error and exits with status **2**.

Expected output of `ebro-count /opt/rhcsa/qa-06/samples`:

```text
north.log 12
south.log 0
west.log 7
total 19
```

## Hints

### Hint 1

`$#` is the number of arguments, `$1` the first one. `>&2` sends the output of `echo` to standard error, and `exit 2` ends the script with that status.

### Hint 2

`for f in "$1"/*.log` loops over the files in alphabetical order. If nothing matches, the pattern stays as it is, so test `[ -f "$f" ]` inside the loop.

### Hint 3

`wc -l < "$f"` prints only the number (with a file name argument it prints the name too). `basename "$f"` removes the directory. Add up with `total=$((total + n))`.

## Checks

- /usr/local/bin/ebro-count can be executed by any user
- With no argument or two arguments it prints the usage line to standard error and exits with 2
- For /opt/rhcsa/qa-06/samples it prints the three counts and total 19
- For another directory it prints the right counts and total

## Solution

```bash
sudo tee /usr/local/bin/ebro-count >/dev/null <<'EOF'
#!/bin/bash
if [ "$#" -ne 1 ]; then
  echo "Usage: ebro-count DIRECTORY" >&2
  exit 2
fi
total=0
for f in "$1"/*.log; do
  [ -f "$f" ] || continue
  n=$(wc -l < "$f")
  echo "$(basename "$f") $n"
  total=$((total + n))
done
echo "total $total"
exit 0
EOF
sudo chmod 755 /usr/local/bin/ebro-count
ebro-count /opt/rhcsa/qa-06/samples
ebro-count; echo "status $?"
```

Why it works: the test at the top deals with wrong input first, so the rest of the script can rely on `$1`. The shell expands `*.log` in sorted order and only in the directory named, which gives the alphabetical order and leaves subdirectories out. `wc -l < file` reads from standard input and therefore prints the bare number. Mode 755 lets everyone read and execute the file, and `/usr/local/bin` is in the `PATH` of every user.
