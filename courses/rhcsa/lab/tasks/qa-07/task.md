---
id: qa-07
title: Script that reports what each argument is
domain: scripts
competency: sh-scripts
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
---

## Task

On `cp1`, the script `/usr/local/bin/oder-kind` exists and every user can run it.

1. For each of its arguments, in the order given, it prints one line: the argument, one space, and one of the words `file` (a regular file), `directory` (a directory) or `missing` (nothing with that name exists).
2. The exit status is **0** when no argument was `missing`, and **1** when at least one was.
3. Called without arguments, it prints `Usage: oder-kind PATH...` to standard error and exits with status **2**.

Expected output of `oder-kind /opt/rhcsa/qa-07/report.txt /opt/rhcsa/qa-07/archive /opt/rhcsa/qa-07/nothing` (exit status 1):

```text
/opt/rhcsa/qa-07/report.txt file
/opt/rhcsa/qa-07/archive directory
/opt/rhcsa/qa-07/nothing missing
```

## Hints

### Hint 1

`for p in "$@"` loops over all arguments, each kept as one word. `$#` is their number.

### Hint 2

`[ -f "$p" ]` is true for a regular file, `[ -d "$p" ]` for a directory. `if ... elif ... else ... fi` chooses between three cases.

### Hint 3

Keep the exit status in a variable: start with `rc=0`, set `rc=1` in the `missing` branch, and end with `exit "$rc"`.

## Checks

- /usr/local/bin/oder-kind can be executed by any user
- Without arguments it prints the usage line to standard error and exits with 2
- It prints file, directory or missing for each argument, in the order given
- It exits with 0 when everything exists and with 1 when something is missing

## Solution

```bash
sudo tee /usr/local/bin/oder-kind >/dev/null <<'EOF'
#!/bin/bash
if [ "$#" -eq 0 ]; then
  echo "Usage: oder-kind PATH..." >&2
  exit 2
fi
rc=0
for p in "$@"; do
  if [ -f "$p" ]; then
    echo "$p file"
  elif [ -d "$p" ]; then
    echo "$p directory"
  else
    echo "$p missing"
    rc=1
  fi
done
exit "$rc"
EOF
sudo chmod 755 /usr/local/bin/oder-kind
oder-kind /opt/rhcsa/qa-07/report.txt /opt/rhcsa/qa-07/archive /opt/rhcsa/qa-07/nothing; echo "status $?"
oder-kind; echo "status $?"
```

Why it works: `"$@"` expands to the arguments one by one, in order, so the loop body runs once per argument. The tests `-f` and `-d` ask the file system what the name is; the `else` branch catches everything that is neither and remembers the failure in `rc`, which becomes the exit status at the end. Messages about wrong use go to standard error with `>&2`, so they never mix with the normal output.
