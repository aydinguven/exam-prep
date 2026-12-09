---
id: sw-rpm-03
title: Install, update and remove packages from local RPM files
domain: software
competency: sw-rpm
host: cp1
minutes: 6
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Managing software with the DNF tool
    url: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/html/managing_software_with_the_dnf_tool/index
---

## Task

Package files have been delivered to `cp1` in `/opt/rhcsa/sw-rpm-03/`. They are in no repository and they are not signed.

1. Install the package in the file `/opt/rhcsa/sw-rpm-03/tourmaline-utils-1.0-1.noarch.rpm`.
2. The package `amethyst-core` is installed in version 1.0. Update it to the version in the file `/opt/rhcsa/sw-rpm-03/updates/amethyst-core-2.0-1.noarch.rpm`. Only the new version may remain installed.
3. Remove the package `sapphire-docs`, which is installed on the machine now.

## Hints

### Hint 1

A package file can be installed without a repository, by giving the path of the file instead of a package name. Both `rpm` and `dnf` can do it.

### Hint 2

`rpm -qp <file>` asks a package file what it is (add `-i` for the description, `-l` for the file list). `rpm -q <name>` asks the database of installed packages.

### Hint 3

`sudo rpm -ivh <file>` installs, `sudo rpm -Uvh <file>` upgrades (and installs if the package is not there yet), `sudo rpm -e <name>` erases. With `dnf`: `sudo dnf install ./<file>`; the `./` or a full path tells it that this is a file.

## Checks

- The package tourmaline-utils is installed in version 1.0
- The installed version of amethyst-core is 2.0
- The package sapphire-docs is no longer installed

## Solution

```bash
cd /opt/rhcsa/sw-rpm-03
rpm -qpi tourmaline-utils-1.0-1.noarch.rpm
sudo rpm -ivh tourmaline-utils-1.0-1.noarch.rpm
sudo rpm -Uvh updates/amethyst-core-2.0-1.noarch.rpm
sudo rpm -e sapphire-docs
rpm -q tourmaline-utils amethyst-core sapphire-docs
```

With `dnf`, which also fetches dependencies from the repositories when a package has any: `sudo dnf install -y ./tourmaline-utils-1.0-1.noarch.rpm ./updates/amethyst-core-2.0-1.noarch.rpm` and `sudo dnf remove -y sapphire-docs`.

Why it works: an `.rpm` file contains the files of the package and its metadata, so nothing else is needed to install it when it has no missing dependencies. `rpm -i` only installs; used on a newer version of an installed package it would try to keep both and fail on the conflicting files, which is why an update is `-U`: it installs the new version and erases the old one in one transaction. `rpm -e` takes the package name, not the file name. The `rpm` commands work without any network. `dnf install ./file.rpm` does the same and resolves dependencies, but it reads the repository metadata first and so may want the network.

Not verified on a real machine: that `rpmbuild` on the RHEL 10 family builds the practice packages from the minimal spec in `setup.sh` and names the files exactly `<name>-<version>-1.noarch.rpm`, and the exact documentation URL above.
