---
id: nav-run-01
title: Run part of a playbook on one host with an extra variable
domain: running
competency: nav-run
host: cp1
minutes: 10
difficulty: 1
kind: build
snapshot: false
docs:
  - label: ansible-playbook command
    url: https://docs.ansible.com/ansible/latest/cli/ansible-playbook.html
  - label: Tags
    url: https://docs.ansible.com/ansible/latest/playbook_guide/playbooks_tags.html
---

## Task

Work on `cp1` in `/home/student/rhce/nav-run-01`. The folder holds an `ansible.cfg`, an `inventory` with the groups `active` and `standby`, and a finished playbook `site.yml`. Do not edit `site.yml` or the inventory.

1. Without running anything on the managed nodes, save the list of tasks in `site.yml` together with their tags into the file `tasks.txt` in the project folder.
2. Run `site.yml` so that this, and nothing else, happens:
   - Only the host in the group `standby` is touched.
   - Only the task that writes `/etc/titanium-banner` runs.
   - The file contains exactly the line `titanium banner: maintenance`.

Use either `ansible-playbook` or `ansible-navigator run`; both take the same options here. If you ran too much, start over with `sudo rhce setup nav-run-01`.

## Hints

### Hint 1

Read `site.yml` first: which variable feeds the banner text, and which tag does each task carry? `ansible-playbook --help` lists options that show what a run would do without doing it.

### Hint 2

`--list-tasks` prints the tasks and their tags, `--list-hosts` the hosts a run would reach. `--limit` takes a host or group pattern, `--tags` a tag name.

### Hint 3

A variable given with `-e name=value` on the command line beats the value under `vars:` in the play. The task without a tag is skipped as soon as `--tags` is used.

## Checks

- site.yml is unchanged
- tasks.txt lists the tasks of site.yml with the tags banner and marker
- /etc/titanium-banner on w2 holds the line titanium banner: maintenance
- w2 has neither /etc/titanium-marker nor /etc/titanium-audit
- w1 has none of the three titanium files

## Solution

```bash
cd ~/rhce/nav-run-01
ansible-playbook site.yml --list-tasks > tasks.txt
ansible-playbook site.yml --limit standby --tags banner -e banner_text=maintenance --list-hosts
ansible-playbook site.yml --limit standby --tags banner -e banner_text=maintenance
```

The same run with the navigator (the settings in `~/.ansible-navigator.yml` make it print plain output):

```bash
ansible-navigator run site.yml --limit standby --tags banner -e banner_text=maintenance
```

Why it works: the play says `hosts: all`, and `--limit` narrows that to the hosts that are also in the pattern given, here the group `standby`. `--tags banner` runs only tasks that carry that tag; untagged tasks are left out. Extra variables from `-e` have the highest precedence of all, so they replace `banner_text: default` from the play for this run only. `--list-tasks` and `--list-hosts` parse the playbook and the inventory and stop, which makes them a safe way to check a command line before using it.
