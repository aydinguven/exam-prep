---
id: za-16
title: Cron job for a user, archive a directory and fetch it
domain: plays
competency: play-modules
host: cp1
minutes: 15
difficulty: 2
kind: build
snapshot: false
docs:
  - label: ansible.builtin.cron module
    url: https://docs.ansible.com/ansible/latest/collections/ansible/builtin/cron_module.html
  - label: community.general.archive module
    url: https://docs.ansible.com/ansible/latest/collections/community/general/archive_module.html
  - label: ansible.builtin.fetch module
    url: https://docs.ansible.com/ansible/latest/collections/ansible/builtin/fetch_module.html
---

## Task

Work on `cp1` in the project directory `/home/student/rhce/exam-a`, with the `ansible.cfg` and the inventory from za-01. The hosts of `test` and `prod` have a user `dunlin` and a directory `/srv/dunlin/data` with a few files.

Write the playbook `dunlin.yml`. For every host in `test` and `prod`, and no other host, it reaches this state:

1. The user `dunlin` has one cron job, named `dunlin sync`, that runs `/usr/bin/logger dunlin sync` every 10 minutes.
2. The directory `/srv/dunlin/data` is packed into the gzip-compressed tar archive `/srv/dunlin/dunlin-data.tar.gz` on the host.
3. A copy of that archive is on the control node, in the project directory, as `dunlin-fetched/dunlin-<inventory name of the host>.tar.gz`, for example `dunlin-fetched/dunlin-w1.tar.gz`.

Run the playbook.

## Hints

### Hint 1

Three tasks, three modules: one for cron entries, one that packs files on the managed host, one that copies a file from the managed host to the control node (the opposite direction of `copy`). `ansible-doc -l | grep -E 'cron|archive|fetch'`.

### Hint 2

In `ansible.builtin.cron`, `name:` is the label Ansible writes as a comment above the entry and uses to find it again, `user:` is whose crontab it is, and `minute: "*/10"` means every 10 minutes. Fields you leave out stay `*`.

### Hint 3

`ansible.builtin.fetch` normally stores a file as `<dest>/<host>/<full path>`. With `flat: true`, `dest` is the exact file name, and it can contain `{{ inventory_hostname }}`.

## Checks

- dunlin.yml passes the syntax check
- The crontab of dunlin on w1 and w2 runs /usr/bin/logger dunlin sync every 10 minutes
- The cron entry carries the name dunlin sync and is the only job of dunlin
- /srv/dunlin/dunlin-data.tar.gz on w1 and w2 is a gzip-compressed tar archive that holds host.txt
- dunlin-fetched/dunlin-w1.tar.gz in the project directory holds the data of w1
- dunlin-fetched/dunlin-w2.tar.gz in the project directory holds the data of w2

## Solution

`dunlin.yml`:

```yaml
---
- name: Dunlin job and archive
  hosts: test,prod
  tasks:
    - name: Schedule the sync message
      ansible.builtin.cron:
        name: dunlin sync
        user: dunlin
        minute: "*/10"
        job: /usr/bin/logger dunlin sync
        state: present

    - name: Pack the data directory
      community.general.archive:
        path: /srv/dunlin/data
        dest: /srv/dunlin/dunlin-data.tar.gz
        format: gz
        owner: root
        group: root
        mode: "0644"

    - name: Bring the archive to the control node
      ansible.builtin.fetch:
        src: /srv/dunlin/dunlin-data.tar.gz
        dest: "dunlin-fetched/dunlin-{{ inventory_hostname }}.tar.gz"
        flat: true
```

```bash
cd ~/rhce/exam-a
ansible-playbook --syntax-check dunlin.yml
ansible-playbook dunlin.yml
ansible test,prod -a "crontab -l -u dunlin"
ls -l dunlin-fetched
tar -tzf dunlin-fetched/dunlin-w1.tar.gz
```

Why it works: the cron module writes a comment line `#Ansible: dunlin sync` above the job and looks for that label on the next run, so the entry is updated in place instead of being added again; a cron task without `name` would add a new line on every run. `archive` runs on the managed host and packs what is there; `format: gz` on a directory gives a gzip-compressed tar file. `fetch` then copies from each managed host to the control node. Without `flat: true` both hosts would write below `dunlin-fetched/<host>/srv/dunlin/`; with it, `dest` is the file name itself, and `inventory_hostname` in it keeps the two hosts from overwriting each other. A relative `dest` starts at the directory of the playbook.

Not verified on a real machine: the exact form of the crontab line (`*/10 * * * * /usr/bin/logger dunlin sync`) that the check expects from the cron module; that a relative `dest` of `ansible.builtin.fetch` is resolved against the playbook directory; and the member paths inside the archive made by `community.general.archive` (the checks only look for a member whose name ends in `host.txt`).
