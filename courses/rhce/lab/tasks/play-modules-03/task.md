---
id: play-modules-03
title: Edit lines with back-references, label a directory and unpack an archive
domain: plays
competency: play-modules
host: cp1
minutes: 25
difficulty: 3
kind: build
snapshot: false
docs:
  - label: ansible.builtin.lineinfile module
    url: https://docs.ansible.com/ansible/latest/collections/ansible/builtin/lineinfile_module.html
  - label: community.general.sefcontext module
    url: https://docs.ansible.com/ansible/latest/collections/community/general/sefcontext_module.html
  - label: ansible.builtin.unarchive module
    url: https://docs.ansible.com/ansible/latest/collections/ansible/builtin/unarchive_module.html
---

## Task

Work on `cp1` in `/home/student/rhce/play-modules-03`. The folder holds an `ansible.cfg` and an `inventory` with the group `fileservers` (both managed nodes). Every node has the file `/etc/sumac/sshd_test.conf`, a practice copy in the style of `sshd_config` that no service reads. Look at it first. On `cp1` waits the archive `/opt/rhce/play-modules-03/sumac-docs.tar.gz`.

Create the playbook `sumac.yml`. On every host in `fileservers` it gives this result:

1. In `/etc/sumac/sshd_test.conf`:
   - `PermitRootLogin no` is an active line, and no other line mentions `PermitRootLogin`.
   - `MaxAuthTries 3` is an active line, and no other line mentions `MaxAuthTries`.
   - Every option whose name ends in `Forwarding` is set to `no`. The playbook does not list these options by name.
   - All other lines, and the order of the lines, are unchanged.
2. The group `sumac` exists.
3. The directory `/srv/sumac-data` exists with owner `root`, group `sumac`, mode `2775` and the SELinux type `public_content_t`. A persistent SELinux rule gives that type to the directory and everything below it.
4. `/etc/sumac/data` is a symbolic link to `/srv/sumac-data`.
5. The archive from `cp1` is unpacked into `/srv/sumac-data`, so that `/srv/sumac-data/sumac-docs/README.txt` exists with the right SELinux type.

Never touch `/etc/ssh/sshd_config`. Run the playbook. A second run must report no changes.

## Hints

### Hint 1

`ansible.builtin.lineinfile` works on one line: `regexp` finds it, `line` replaces it, and a pattern such as `'^#?PermitRootLogin\s'` matches the line with or without the comment sign. `ansible.builtin.replace` works on every match in the file.

### Hint 2

A part of the pattern in parentheses can be used again in the new text as `\1`: that is a back-reference. `replace` with `regexp: '^(\w+Forwarding)\s+yes$'` and `replace: '\1 no'` keeps each option name and changes only the value. `lineinfile` does the same when you set `backrefs: true`.

### Hint 3

A context given with `setype:` on `ansible.builtin.file` lasts only until the next relabel. The persistent rule is `community.general.sefcontext` with `target: '/srv/sumac-data(/.*)?'`; `restorecon -R` then applies the rule to files that exist. `ansible.builtin.unarchive` copies an archive from the control node and unpacks it on the node in one task.

## Checks

- sumac.yml passes the syntax check
- sshd_test.conf on both nodes has PermitRootLogin no as its only PermitRootLogin line
- sshd_test.conf on both nodes has MaxAuthTries 3 as its only MaxAuthTries line
- All three Forwarding options are set to no on both nodes
- The other four lines of sshd_test.conf are unchanged and the file still has nine lines on both nodes
- /srv/sumac-data is a directory with owner root, group sumac and mode 2775 on both nodes
- /srv/sumac-data has the SELinux type public_content_t and a persistent rule for it on both nodes
- /etc/sumac/data is a symbolic link to /srv/sumac-data on both nodes
- The archive is unpacked: /srv/sumac-data/sumac-docs/README.txt holds the line Sumac documentation on both nodes
- The unpacked files have the SELinux type public_content_t on both nodes

## Solution

```bash
cd ~/rhce/play-modules-03
ansible all -a "cat /etc/sumac/sshd_test.conf"
tar -tzf /opt/rhce/play-modules-03/sumac-docs.tar.gz
```

`sumac.yml`:

```yaml
---
- name: File content, attributes and an archive
  hosts: fileservers
  tasks:
    - name: Forbid root logins
      ansible.builtin.lineinfile:
        path: /etc/sumac/sshd_test.conf
        regexp: '^#?PermitRootLogin\s'
        line: PermitRootLogin no

    - name: Allow three authentication tries
      ansible.builtin.lineinfile:
        path: /etc/sumac/sshd_test.conf
        regexp: '^#?(MaxAuthTries)\s.*$'
        line: '\1 3'
        backrefs: true

    - name: Switch every forwarding option off
      ansible.builtin.replace:
        path: /etc/sumac/sshd_test.conf
        regexp: '^(\w+Forwarding)\s+yes$'
        replace: '\1 no'

    - name: Create the group
      ansible.builtin.group:
        name: sumac
        state: present

    - name: Record the SELinux type for the directory tree
      community.general.sefcontext:
        target: '/srv/sumac-data(/.*)?'
        setype: public_content_t
        state: present

    - name: Create the shared directory
      ansible.builtin.file:
        path: /srv/sumac-data
        state: directory
        owner: root
        group: sumac
        mode: "2775"
        setype: public_content_t

    - name: Link to the directory
      ansible.builtin.file:
        src: /srv/sumac-data
        dest: /etc/sumac/data
        state: link

    - name: Unpack the archive from the control node
      ansible.builtin.unarchive:
        src: /opt/rhce/play-modules-03/sumac-docs.tar.gz
        dest: /srv/sumac-data

    - name: Apply the SELinux rule to everything in the directory
      ansible.builtin.command:
        cmd: restorecon -Rv /srv/sumac-data
      register: sumac_relabel
      changed_when: sumac_relabel.stdout | length > 0
```

```bash
ansible-playbook --syntax-check sumac.yml
ansible-playbook sumac.yml
ansible-playbook sumac.yml      # second run: changed=0
ansible all -a "ls -ldZ /srv/sumac-data /etc/sumac/data"
```

Why it works: `lineinfile` replaces the line its `regexp` matches; `#?` makes the comment sign optional, so the commented default becomes the active setting, and on the second run the same pattern matches the new line, which already reads as wanted. With `backrefs: true` the `line` may use `\1`, the text matched by the first pair of parentheses, and if nothing matches the file is left alone instead of getting a new line at the end. `replace` handles all three forwarding lines in one task: `(\w+Forwarding)` remembers each option name and `\1 no` writes it back with the new value. After that no line ends in `yes` any more, so the pattern finds nothing on the next run. Mode `2775` has the set-GID bit: files created in the directory inherit its group. `sefcontext` stores the rule in the SELinux policy, which is what `semanage fcontext -a` does; it does not relabel anything, so `setype` labels the directory now and `restorecon` labels what `unarchive` created. `restorecon -v` prints a line for each file it changes, and `changed_when` turns "no output" into "ok". `unarchive` takes `src` from the control node unless `remote_src: true` says the archive is already on the managed node.

Not verified on a real machine: that `ansible.builtin.unarchive` reports no change on a second run when the target directory has the set-GID bit (it compares owner and group of the unpacked files with the archive; if it reports "changed" every time, add `group: sumac` to the task); that files unpacked below a `public_content_t` directory inherit that type before `restorecon` runs; and that `semanage fcontext -l -C` lists the rule added by `community.general.sefcontext`.
