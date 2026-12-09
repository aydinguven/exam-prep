---
id: za-04
title: Navigator settings and a selective run of a provided playbook
domain: running
competency: nav-run
host: cp1
minutes: 10
difficulty: 2
kind: build
snapshot: false
docs:
  - label: ansible-navigator settings
    url: https://docs.ansible.com/projects/navigator/settings/
  - label: ansible-playbook command line
    url: https://docs.ansible.com/ansible/latest/cli/ansible-playbook.html
  - label: Tags
    url: https://docs.ansible.com/ansible/latest/playbook_guide/playbooks_tags.html
---

## Task

Work on `cp1` in the project directory `/home/student/rhce/exam-a`, with the `ansible.cfg` and the inventory from za-01. The directory holds a finished playbook, `osprey.yml`. Do not edit it.

1. Create `ansible-navigator.yml` in the project directory so that `ansible-navigator`, started there, uses no execution environment, prints plain output like `ansible-playbook`, and writes no playbook artifact files.
2. With `ansible-navigator`, run `osprey.yml` so that this, and nothing else from the playbook, is the result:
   - the host in `prod` has the file `/etc/osprey-banner` with the line `osprey banner: maintenance`,
   - no host has `/etc/osprey-marker` or `/etc/osprey-audit`,
   - no other host has `/etc/osprey-banner`.

## Hints

### Hint 1

Read the playbook first: three tasks on all hosts, two of them tagged, one variable with a default. `ansible-navigator run --help` shows that `run` takes the options of `ansible-playbook` for limiting hosts, choosing tags and setting variables.

### Hint 2

`ansible-navigator settings --sample` prints a commented settings file. The three keys are `execution-environment` / `enabled`, `mode` and `playbook-artifact` / `enable`. A settings file in the current directory is used instead of the one in your home directory, so it must carry all three itself.

### Hint 3

`-l` (or `--limit`) picks the hosts, `-t` (or `--tags`) the tasks, and `-e name=value` sets a variable that beats the one in the play. `--list-tasks` and `--list-hosts` show what a run would do without doing it.

## Checks

- osprey.yml is unchanged
- osprey.yml passes the syntax check
- ansible-navigator.yml in the project directory disables the execution environment
- ansible-navigator.yml sets the mode stdout
- ansible-navigator.yml switches playbook artifacts off
- /etc/osprey-banner on w2 holds the line osprey banner: maintenance
- w2 has the banner and neither /etc/osprey-marker nor /etc/osprey-audit
- w2 has the banner and w1 and cp1 have none of the three osprey files

## Solution

`ansible-navigator.yml`:

```yaml
---
ansible-navigator:
  execution-environment:
    enabled: false
  mode: stdout
  playbook-artifact:
    enable: false
```

```bash
cd ~/rhce/exam-a
ansible-navigator run osprey.yml --list-tasks
ansible-navigator run osprey.yml --limit prod --tags banner -e osprey_text=maintenance
ansible all -a "ls /etc/osprey-banner /etc/osprey-marker /etc/osprey-audit"
```

Why it works: `ansible-navigator` reads one settings file, and `ansible-navigator.yml` in the current directory is found before `~/.ansible-navigator.yml`. By default it would start the playbook inside a container image and open a text interface; `enabled: false` makes it use the `ansible-core` installed on `cp1` and `mode: stdout` prints the usual output. `--limit prod` narrows `hosts: all` to one group without touching the playbook. `--tags banner` runs only the task with that tag, so the marker task (another tag) and the audit task (no tag) are skipped. A variable given with `-e` has the highest precedence and replaces the `vars:` value in the play. Connection settings such as `remote_user` and `become` still come from `ansible.cfg`.

Not verified on a real machine: that a settings file in the project directory replaces the one in the home directory rather than being merged with it.
