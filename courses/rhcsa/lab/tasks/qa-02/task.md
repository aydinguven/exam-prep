---
id: qa-02
title: Package repository and a package from it
domain: software
competency: sw-rpm
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
---

## Task

On `cp1`, the directory `/opt/rhcsa/qa-02/repo` holds a package repository.

1. It is configured as a repository with the id `rhine`.
2. The repository is enabled. Package signatures are not checked for it.
3. The package `rhine-tools` from that repository is installed.

The repository must still be configured after a reboot.

## Hints

### Hint 1

A repository is a section in a file that ends in `.repo` under `/etc/yum.repos.d/`. The name in square brackets is the repository id. `man dnf.conf` lists the keys under "REPO OPTIONS".

### Hint 2

A directory on the machine itself is given as a URL that starts with `file://`, followed by the full path, which makes three slashes in a row.

### Hint 3

Four keys are enough: `name`, `baseurl`, `enabled`, `gpgcheck`. `dnf repolist` shows whether the repository is seen, and `dnf --disablerepo='*' --enablerepo=rhine list available` what it offers.

## Checks

- A repository with the id rhine is defined in /etc/yum.repos.d
- Repository rhine points at the directory /opt/rhcsa/qa-02/repo
- Repository rhine is enabled and does not check package signatures
- Package rhine-tools is installed

## Solution

```bash
sudo tee /etc/yum.repos.d/rhine.repo >/dev/null <<'EOF'
[rhine]
name=Rhine
baseurl=file:///opt/rhcsa/qa-02/repo
enabled=1
gpgcheck=0
EOF
dnf repolist
sudo dnf -y install rhine-tools
rpm -q rhine-tools
```

Without a network, `sudo dnf -y --disablerepo='*' --enablerepo=rhine install rhine-tools` keeps `dnf` from asking the other repositories.

Why it works: `dnf` reads every `*.repo` file in `/etc/yum.repos.d/` each time it runs, so a file there is all the persistence that is needed. A repository is a directory with packages and a `repodata` directory that describes them; `baseurl` may point at it with `file://` as well as with `http://`. `gpgcheck=0` tells `dnf` not to ask for a signature, which these lab packages do not have. `dnf` then searches all enabled repositories together and finds `rhine-tools` in this one only.

Not verified on a real machine: that `rpm-build` and `createrepo_c`, which the setup script installs to build the repository, are in the AppStream repository of the RHEL 10 family without enabling CRB.
