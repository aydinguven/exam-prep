---
id: sw-rpm-02
title: Repair a repository, update a package and find who provides a file
domain: software
competency: sw-rpm
host: cp1
minutes: 10
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Managing software with the DNF tool
    url: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/html/managing_software_with_the_dnf_tool/index
---

## Task

A colleague defined a repository with the id `rigel` on `cp1` in `/etc/yum.repos.d/rigel.repo`. Its packages are stored on this machine below `/opt/rhcsa/sw-rpm-02/`. `dnf` cannot find any package in it.

1. Repair the repository so that `dnf` can use it. Keep the id `rigel` and keep it enabled.
2. The package `pulsar` is installed in version 1.0. Update it to the newest version that `rigel` offers.
3. Install the package that provides the file `/usr/bin/magnetar-scan`.
4. Write the name of that package (the name only, without version) to `/opt/rhcsa/sw-rpm-02/rigel-owner.txt`.

## Hints

### Hint 1

Ask dnf about that one repository and read what it complains about: `dnf --refresh --repo rigel repolist -v` or `dnf --repo rigel list available`.

### Hint 2

`baseurl` must be the directory that contains a `repodata` directory. Look below `/opt/rhcsa/sw-rpm-02/` with `ls` and compare with the path in the `.repo` file.

### Hint 3

`dnf provides <path>` names the package that ships a file, also for packages that are not installed. `sudo dnf upgrade <package>` updates one package.

## Checks

- dnf lists rigel as an enabled repository
- dnf can read the packages of rigel
- The installed version of pulsar is 2.0
- The package that provides /usr/bin/magnetar-scan is installed
- rigel-owner.txt holds the name of that package

## Solution

```bash
cat /etc/yum.repos.d/rigel.repo          # baseurl=file:///opt/rhcsa/sw-rpm-02/rpms
ls /opt/rhcsa/sw-rpm-02/                 # the directory is called repo, and holds repodata/
sudo sed -i 's#sw-rpm-02/rpms#sw-rpm-02/repo#' /etc/yum.repos.d/rigel.repo
sudo dnf clean all
dnf --repo rigel list available
sudo dnf upgrade -y pulsar
dnf provides /usr/bin/magnetar-scan      # magnetar
sudo dnf install -y magnetar
echo magnetar > /opt/rhcsa/sw-rpm-02/rigel-owner.txt
rpm -q pulsar magnetar
```

Why it works: the only fault was the path in `baseurl`. DNF downloads `repodata/repomd.xml` from that location, and a directory that does not exist gives it nothing to read. This file also sets `skip_if_unavailable=1`, which is why `dnf` did not stop with an error but quietly ignored the repository; without that line every `dnf` command would have failed loudly, which is easier to notice. `dnf clean all` throws away cached metadata so the next command reads the repaired repository. `dnf upgrade <package>` moves to the newest version any enabled repository offers. `dnf provides` searches the file lists of all repositories; `rpm -qf <file>` answers the same question only for files of packages that are already installed.

Not verified on a real machine: that `rpmbuild` on the RHEL 10 family builds the practice packages from the minimal spec in `setup.sh`, that `dnf provides` finds `/usr/bin/magnetar-scan` from the metadata `createrepo_c` writes by default (files under `/usr/bin` are in the primary metadata, so it should), and the exact documentation URL above.
