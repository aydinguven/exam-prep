---
id: qa-03
title: System-wide Flatpak remote
domain: software
competency: sw-flatpak
host: cp1
minutes: 5
difficulty: 1
kind: build
snapshot: false
---

## Task

On `cp1`, a Flatpak remote exists with these properties:

- name: `loire`
- source: `https://dl.flathub.org/repo/flathub.flatpakrepo`
- it is system-wide: every user of the machine can install from it

No application has to be installed.

## Hints

### Hint 1

`flatpak remotes` lists the remotes, `flatpak remote-add` adds one. `man flatpak-remote-add` shows the form: a name, then a location.

### Hint 2

Flatpak has two installations: `--system` (the default, needs root) and `--user` (only for the user who runs the command). `flatpak remotes --system` must show `loire`.

## Checks

- A system-wide Flatpak remote named loire exists
- Remote loire points at the Flathub repository

## Solution

```bash
sudo flatpak remote-add --system --if-not-exists loire https://dl.flathub.org/repo/flathub.flatpakrepo
flatpak remotes --system --columns=name,url,options
```

Why it works: a `.flatpakrepo` file describes a repository (its URL and its signing key); `remote-add` downloads it and stores the remote under the name you choose. The system installation lives in `/var/lib/flatpak`, is shared by all users and needs root to change, which is why the command runs with `sudo`. A remote added with `--user` would be stored in the home directory of one user only.

Not verified on a real machine: the column names accepted by `flatpak remotes --columns` (`name`, `url`, `options`) on the Flatpak version in the RHEL 10 family; the check uses `name` and `url`.
