---
id: cfg-ansible-02
title: Write an ansible-navigator.yml for a project
domain: configure
competency: cfg-ansible
host: cp1
minutes: 10
difficulty: 1
kind: build
snapshot: false
docs:
  - label: ansible-navigator settings
    url: https://docs.ansible.com/projects/navigator/settings/
---

## Task

Work on `cp1` in `/home/student/rhce/cfg-ansible-02`. The folder holds an `ansible.cfg` without an inventory setting, an inventory file named `nickel-hosts` and a playbook `ping.yml`.

Create the settings file `ansible-navigator.yml` in this folder so that `ansible-navigator`, started here:

1. does not use an execution environment (it runs the Ansible installed on `cp1`),
2. prints plain output like `ansible-playbook` instead of opening the text interface,
3. writes no playbook artifact files,
4. uses the inventory file `nickel-hosts` without `-i` on the command line,
5. writes its log to `nickel-navigator.log` in the project folder.

Then `ansible-navigator run ping.yml` must reach both managed nodes.

## Hints

### Hint 1

Everything sits under one top-level key, `ansible-navigator:`. `ansible-navigator settings --sample` prints a complete commented example; `ansible-navigator settings --effective` shows what is in force and where each value comes from.

### Hint 2

The keys you need are `execution-environment` / `enabled`, `mode`, `playbook-artifact` / `enable`, `ansible` / `inventory` / `entries` (a list) and `logging` / `file`. Note `enabled` in one place and `enable` in the other.

### Hint 3

Your home directory already has a `~/.ansible-navigator.yml`. A settings file in the current folder is used instead of it, not merged with it, so the project file must carry every setting itself.

## Checks

- ansible-navigator.yml is valid YAML with the top-level key ansible-navigator
- The execution environment is disabled
- The mode is stdout
- Playbook artifacts are switched off
- The inventory entries name the file nickel-hosts
- The log file is nickel-navigator.log in the project folder

## Solution

`ansible-navigator.yml`:

```yaml
---
ansible-navigator:
  ansible:
    inventory:
      entries:
        - nickel-hosts
  execution-environment:
    enabled: false
  logging:
    file: nickel-navigator.log
  mode: stdout
  playbook-artifact:
    enable: false
```

```bash
cd ~/rhce/cfg-ansible-02
ansible-navigator run ping.yml
ansible-navigator settings --effective | less
```

Why it works: `ansible-navigator` looks for one settings file: first the path in `ANSIBLE_NAVIGATOR_CONFIG`, then `ansible-navigator.yml` (or `.yaml`, `.json`) in the current folder, then `.ansible-navigator.yml` in the home directory. By default it starts playbooks inside a container image (the execution environment) and shows an interactive screen; `enabled: false` makes it use the local `ansible-core` and `mode: stdout` gives the familiar output. With artifacts on, every run would leave a `*-artifact-*.json` file next to the playbook. Settings that belong to Ansible itself, such as `remote_user` and `become`, still come from `ansible.cfg`.

Not verified on a real machine: that a relative `logging: file` and a relative inventory entry are resolved against the folder of the settings file in the installed ansible-navigator version, and the rule that a project settings file replaces the one in the home directory rather than merging with it. The checks only read the YAML file; they do not start `ansible-navigator`.
