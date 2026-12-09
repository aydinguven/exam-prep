---
id: tool-shell-01
title: Filter a log with grep, pipes and redirection
domain: tools
competency: tool-shell
host: cp1
minutes: 10
difficulty: 1
kind: build
snapshot: false
---

## Task

The file `/opt/rhcsa/tool-shell-01/orion.log` on `cp1` is an application log. Each line has a date, a time, a level, an IP address and a message. Do not change the log. Create these files in `/opt/rhcsa/tool-shell-01/`:

1. `orion-errors.txt`: every line that contains `ERROR` or `CRITICAL` (upper case), complete and in the original order.
2. `orion-timeout.txt`: every line that **ends** with the word `timeout`. Lines with `timeout` somewhere else do not belong in it.
3. `orion-count.txt`: the number of lines that do **not** contain `DEBUG`. The file holds the number and nothing else.
4. `orion-hosts.txt`: every IP address that appears in the log, one per line, each address once, sorted with plain `sort`.
5. Run this command once, so that its normal output goes to `orion-out.txt` and its error messages go to `orion-err.txt`:

   ```bash
   ls /opt/rhcsa/tool-shell-01/orion.log /opt/rhcsa/tool-shell-01/orion-missing
   ```

## Hints

### Hint 1

`grep` prints the lines that match a pattern. `>` sends what a command prints to a file. `|` sends it to the next command.

### Hint 2

`grep -E` understands `A|B` (either) and `$` (end of line). `-v` inverts the match, `-c` counts lines instead of printing them, `-o` prints only the part that matched.

### Hint 3

Normal output is stream 1 and errors are stream 2. `command > out.txt 2> err.txt` splits them. An IP address as a regular expression: `[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+`.

## Checks

- orion-errors.txt holds exactly the ERROR and CRITICAL lines in their original order
- orion-timeout.txt holds exactly the lines that end with timeout
- orion-count.txt holds only the number of lines without DEBUG
- orion-hosts.txt lists each IP address once in sorted order
- orion-out.txt holds the normal output of the ls command and no error message
- orion-err.txt holds the error message of the ls command and nothing else

## Solution

```bash
cd /opt/rhcsa/tool-shell-01
grep -E 'ERROR|CRITICAL' orion.log > orion-errors.txt
grep 'timeout$' orion.log > orion-timeout.txt
grep -vc DEBUG orion.log > orion-count.txt
grep -oE '[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+' orion.log | sort -u > orion-hosts.txt
ls /opt/rhcsa/tool-shell-01/orion.log /opt/rhcsa/tool-shell-01/orion-missing > orion-out.txt 2> orion-err.txt
```

Why it works: `grep` is case sensitive unless you add `-i`, so the line with "no error reported" is not picked up. `-E` switches to extended regular expressions, where `|` means "or" without a backslash. `$` anchors the pattern to the end of the line, which is what separates "connection timeout" from "timeout value is 30". `-v` selects the lines that do not match and `-c` prints how many there are. `-o` prints only the matched text, so the pipe into `sort -u` sees bare addresses and removes the duplicates. Every process has two output streams: `>` redirects stream 1 (normal output) and `2>` redirects stream 2 (errors), so one run of `ls` fills both files. `man grep` and the REDIRECTION section of `man bash` hold all of this during the exam.
