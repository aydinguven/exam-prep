---
id: nav-run
title: ansible-playbook and ansible-navigator
domain: running
competency: nav-run
order: 1
minutes: 25
---

## The idea

There are two commands that run a playbook, and the exam expects both.

- `ansible-playbook` is part of `ansible-core`. It runs the playbook with the Ansible that is installed on the control node.
- `ansible-navigator` is a front end. By default it starts a container from an image called an **execution environment** and runs Ansible inside it. It also browses documentation, inventories, collections and the results of earlier runs.

An **execution environment** is a container image that holds `ansible-core`, Python libraries and a set of collections. Its purpose is that a playbook runs the same on every control node, because the tools travel with the image. The consequence to remember: inside the container, Ansible sees the collections in the image and your project folder (which is mounted into the container), not what is installed elsewhere on the control node.

**This lab has no such image.** The file `~/.ansible-navigator.yml` on `cp1` sets `execution-environment: enabled: false`, so `ansible-navigator run` uses the Ansible on `cp1`, and `mode: stdout`, so it prints plain output. **The exam provides an image** and tells you where it comes from. There you leave the execution environment on and name the image in `ansible-navigator.yml`.

## Run with ansible-playbook

```bash
ansible-playbook site.yml                      # run it
ansible-playbook --syntax-check site.yml       # parse only
ansible-playbook -C --diff site.yml            # dry run, show file changes
ansible-playbook site.yml -v                   # more detail; up to -vvvv
ansible-playbook site.yml --list-hosts         # hosts each play would reach
ansible-playbook site.yml --list-tasks         # tasks and their tags
ansible-playbook site.yml --list-tags
ansible-playbook site.yml --limit web          # only hosts in this pattern
ansible-playbook site.yml --tags say           # only tasks with this tag
ansible-playbook site.yml --skip-tags say
ansible-playbook site.yml -e greeting=hi       # extra variable, highest precedence
ansible-playbook site.yml -e @vars/extra.yml   # extra variables from a file
ansible-playbook site.yml --start-at-task "Check the connection"
ansible-playbook site.yml -i other-inventory   # another inventory
```

The playbook these examples refer to:

```yaml
---
- name: Demo play for run options
  hosts: all
  gather_facts: false
  vars:
    greeting: hello
  tasks:
    - name: Say something
      ansible.builtin.debug:
        msg: "{{ greeting }} from {{ inventory_hostname }}"
      tags: say

    - name: Check the connection
      ansible.builtin.ping:
```

Read the end of every run. The `PLAY RECAP` has one line per host with the counters `ok`, `changed`, `unreachable`, `failed`, `skipped`, `rescued` and `ignored`. `failed=0` and `unreachable=0` on every line means the run succeeded. `changed=0` on a second run means the playbook is idempotent.

Check mode (`-C`) asks each module what it would do. Modules that cannot predict, such as `ansible.builtin.command`, are skipped, so later tasks that depend on them may fail in check mode although the real run works.

## Run with ansible-navigator

```bash
ansible-navigator run site.yml                    # mode from the settings file
ansible-navigator run site.yml -m stdout          # plain output
ansible-navigator run site.yml -m stdout --limit web --tags say -e greeting=hi
ansible-navigator run site.yml --syntax-check -m stdout
```

Options that `ansible-navigator` does not know itself are passed on to `ansible-playbook`, so `--limit`, `--tags`, `-e`, `-C` and `--diff` work the same.

In the default mode, `interactive`, the run opens a text interface. Type the number of a line to open it (a play, then a task, then the full result of that task for one host), press `Esc` to go back, and type `:q` to quit. `:help` lists the commands.

After a run the navigator writes a **playbook artifact**, a JSON file such as `site-artifact-<timestamp>.json`, unless the settings switch it off. `ansible-navigator replay <file>` opens that run again without touching any host.

## The execution environment settings

```yaml
---
ansible-navigator:
  execution-environment:
    enabled: true
    image: registry.example.com/ee/ee-supported:latest
    pull:
      policy: missing
  mode: stdout
  playbook-artifact:
    enable: false
```

- `image` is the image to use. On the command line: `--eei <image>`.
- `pull: policy: missing` downloads the image only when it is not there yet. On the command line: `--pp missing`.
- `--ee false` switches the execution environment off for one command.
- `ansible-navigator images` lists the images on the machine and what each contains.

The image name above is a placeholder. The exam instructions give the real one. Confirm the key names with `ansible-navigator settings --sample`, because they have changed between navigator versions.

## Find modules and inspect the environment

```bash
ansible-navigator collections -m interactive          # browse collections and their modules
ansible-navigator doc -l -m stdout                    # all modules
ansible-navigator doc ansible.posix.firewalld -m stdout
ansible-navigator inventory --graph -m stdout
ansible-navigator inventory --host w1 -m stdout
ansible-navigator config dump -m stdout
ansible-navigator settings --effective
```

In interactive mode, `ansible-navigator collections` shows a list. Open a collection by its number to see its modules, and a module to read its documentation. This is the answer to "find new modules in available Content Collections": with an execution environment, the list shows what is in the image, which is what your playbook can actually use.

## Exam traps

- A collection installed in `~/.ansible/collections` on the control node is not visible inside an execution environment. Install into `./collections` in the project folder: that folder is mounted into the container.
- Paths outside the project folder (an inventory in `/etc`, a vault password file in `/root`) do not exist inside the container.
- The navigator cannot ask questions well. Prompts such as `--ask-vault-pass` or `-K` may hang or fail when artifacts are on or the mode is interactive. Use a vault password file and passwordless `sudo`.
- `ansible-navigator site.yml` is wrong: the subcommand `run` is required.
- `--syntax-check` finds YAML and structure errors only. A wrong module parameter appears when the task runs.
- With `--tags`, tasks without that tag are skipped, including ones the tagged task depends on.

## Find it on the system

- `ansible-playbook --help`
- `ansible-navigator --help`, `ansible-navigator run --help`
- `ansible-navigator settings --sample`, `ansible-navigator settings --effective`
- `cat ~/.ansible-navigator.yml` to see what this lab sets
- `ansible-doc -t keyword tags` for the `tags` keyword, if your version supports the `keyword` type

## Try it

On `cp1`, as `student`:

```bash
mkdir ~/try-run && cd ~/try-run
printf '[web]\nw1\n\n[db]\nw2\n' > inventory
printf '[defaults]\ninventory = ./inventory\nhost_key_checking = False\n' > ansible.cfg
cat > site.yml <<'EOF'
---
- name: Demo play for run options
  hosts: all
  gather_facts: false
  vars:
    greeting: hello
  tasks:
    - name: Say something
      ansible.builtin.debug:
        msg: "{{ greeting }} from {{ inventory_hostname }}"
      tags: say

    - name: Check the connection
      ansible.builtin.ping:
EOF
ansible-playbook --syntax-check site.yml
ansible-playbook site.yml --list-tasks
ansible-playbook site.yml --limit web --tags say -e greeting=hi
ansible-navigator run site.yml --limit db
cat ~/.ansible-navigator.yml
ansible-navigator settings --effective | grep -i -A3 execution
cd ~ && rm -rf ~/try-run
```

Then do the tasks for this topic.
