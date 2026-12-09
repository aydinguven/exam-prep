---
id: sh-scripts-02
title: Write a script that looks up accounts from a list
domain: scripts
competency: sh-scripts
host: cp1
minutes: 18
difficulty: 3
kind: build
snapshot: false
---

## Task

On `cp1`, write the script `/opt/rhcsa/sh-scripts-02/antares.sh`. It must be executable and run with `bash`. It takes exactly one argument: a file with one account name per line (no empty lines, no spaces in names).

- Called with no argument, it prints `Usage: antares.sh FILE` to **standard error**, nothing to standard output, and exits with code **2**.
- When the argument is not a regular file that can be read, it prints `Error: cannot read <FILE>` to **standard error** (with the argument in place of `<FILE>`), nothing to standard output, and exits with code **3**.
- Otherwise, for each name in the file, in order, it prints one line to standard output:
  - `<name>: uid=<UID> shell=<SHELL>` when an account with that name exists, with its numeric user id and its login shell,
  - `<name>: no such user` when it does not.
- After the last name it prints one summary line: `found=<F> missing=<M>`, the number of names of each kind.
- It then exits with code **0**.

Example with the file `/opt/rhcsa/sh-scripts-02/strangers.txt`:

```text
$ ./antares.sh strangers.txt
antares-ghost: no such user
antares-shade: no such user
found=0 missing=2
```

A second input, `crew.txt` in the same directory, mixes existing and missing accounts.

## Hints

### Hint 1

`getent passwd <name>` prints the account's line from the user database and exits with 0, or prints nothing and exits with 2. The line has seven fields separated by `:`; the third is the UID and the seventh is the shell.

### Hint 2

`for name in $(cat "$file")` loops over the words of a file. `line=$(getent passwd "$name")` keeps the output, and `if` can test the command directly: `if line=$(getent passwd "$name"); then`.

### Hint 3

`echo "$line" | cut -d: -f3` cuts out one field. Count with `found=$((found + 1))`. Test the file with `[ -f "$1" ] && [ -r "$1" ]` before the loop, and send messages to standard error with `>&2`.

## Checks

- antares.sh exists and the lab user can execute it
- Without arguments it prints a usage line on standard error only and exits with 2
- A file that cannot be read gives an error on standard error only and exit code 3
- For crew.txt it prints the UID and shell of each account, the missing name and the summary, and exits with 0
- For strangers.txt it reports every name as missing and the summary found=0 missing=2

## Solution

Create `/opt/rhcsa/sh-scripts-02/antares.sh` with this content:

```bash
#!/bin/bash
if [ "$#" -ne 1 ]; then
  echo "Usage: antares.sh FILE" >&2
  exit 2
fi

file="$1"
if [ ! -f "$file" ] || [ ! -r "$file" ]; then
  echo "Error: cannot read $file" >&2
  exit 3
fi

found=0
missing=0
for name in $(cat "$file"); do
  if line=$(getent passwd "$name"); then
    uid=$(echo "$line" | cut -d: -f3)
    shell=$(echo "$line" | cut -d: -f7)
    echo "$name: uid=$uid shell=$shell"
    found=$((found + 1))
  else
    echo "$name: no such user"
    missing=$((missing + 1))
  fi
done
echo "found=$found missing=$missing"
exit 0
```

```bash
chmod +x /opt/rhcsa/sh-scripts-02/antares.sh
cd /opt/rhcsa/sh-scripts-02
./antares.sh; echo $?
./antares.sh nothing-here; echo $?
./antares.sh crew.txt; echo $?
```

Why it works: the two tests at the top deal with wrong input first, so the rest of the script can assume a readable file. `$(cat "$file")` expands to the words of the file and the `for` loop takes them one at a time; that is safe here because the names contain no spaces (for lines with spaces, `while read -r line; do ... done < "$file"` is the right loop). `if` does not need brackets: it runs any command and looks at its exit code, so `if line=$(getent passwd "$name")` both stores the output and branches on whether the account exists. `getent` asks the same name service the login uses, so it also finds accounts that do not come from `/etc/passwd`. `cut -d: -f3` splits the line at colons and prints the third field. `$(( ))` is shell arithmetic. Messages for people who called the script wrongly go to standard error so that they never end up in a file or pipe that collects the real output.
