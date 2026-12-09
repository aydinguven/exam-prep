---
id: tool-shell-02
title: Find answers in man pages and /usr/share/doc
domain: tools
competency: tool-shell
host: cp1
minutes: 10
difficulty: 2
kind: build
snapshot: false
---

## Task

A tool named `vega-tools` has its documentation installed on `cp1`: man pages and files somewhere under `/usr/share/doc`. The tool itself is not installed, so the documentation is all you have. Answer these questions by writing files in `/opt/rhcsa/tool-shell-02/`. Each answer file holds the answer and nothing else.

1. `vega-section.txt`: the number of the manual section that documents the file `vega.conf`.
2. `vega-default.txt`: the default value of the setting `retention_days`, according to the man page.
3. `vega-option.txt`: the option of the `vegactl` command that verifies the configuration file without applying it, written as on the man page (with its leading dashes).
4. `vega.conf`: an unchanged copy of the example configuration file that the package documentation ships. It is the only file under `/usr/share/doc` that contains the setting `beacon_interval`.
5. `vega-manpath.txt`: the full path of the file that holds the man page of `passwd` in section 5 (the file format, not the command).

## Hints

### Hint 1

`man -k <word>` (the same as `apropos`) searches the names and one-line descriptions of all man pages. The number in brackets is the section. `man 5 passwd` opens a page from one section.

### Hint 2

Inside a man page, `/word` searches forward and `n` jumps to the next hit. `man -w` prints the path of the file instead of showing the page.

### Hint 3

`grep -r <text> /usr/share/doc` searches every file below a directory, and `grep -rl` prints only the file names. `cp` the file it finds.

## Checks

- vega-section.txt holds the manual section of vega.conf
- vega-default.txt holds the default of retention_days from the man page
- vega-option.txt holds the vegactl option that verifies the configuration
- vega.conf is an unchanged copy of the example file from /usr/share/doc
- vega-manpath.txt holds the path of the section 5 man page of passwd

## Solution

```bash
cd /opt/rhcsa/tool-shell-02
man -k vega                      # vega.conf (5), vegactl (8)
echo 5 > vega-section.txt
man 5 vega.conf                  # /retention_days  ->  Default: 45
echo 45 > vega-default.txt
man vegactl                      # /Verify  ->  --dry-check
echo '--dry-check' > vega-option.txt
grep -rl beacon_interval /usr/share/doc
cp /usr/share/doc/vega-tools/examples/vega.conf.example vega.conf
man -w 5 passwd > vega-manpath.txt
```

Why it works: the manual is split into numbered sections. Section 1 is user commands, 5 is file formats, 8 is administration commands. `passwd` exists in section 1 (the command) and in section 5 (the file `/etc/passwd`), and `man passwd` alone shows section 1, so you name the section when you want the other one. `man -k` reads an index that `mandb` builds; if it prints "nothing appropriate" on a fresh system, run `sudo mandb` once, or open the page directly with `man vega.conf`. Packages put READMEs and example configuration files in `/usr/share/doc/<package>/`, and `grep -r` is the quick way to find the one that mentions a setting. The example file sets `retention_days = 14`, but the question asked for the default, which only the man page states.

Not verified on a real machine: that `man -k vega` finds pages under `/usr/local/share/man` right after `mandb` runs in setup, and that `man -w 5 passwd` prints `/usr/share/man/man5/passwd.5.gz` on the RHEL 10 family (the check compares with whatever `man -w 5 passwd` printed during setup). Also not verified: that the man page shows the option as plain `--dry-check` (two ASCII hyphens) when copied from the pager, and that no other file under `/usr/share/doc` on the lab image contains `beacon_interval`.
