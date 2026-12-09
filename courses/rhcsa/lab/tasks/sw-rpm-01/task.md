---
id: sw-rpm-01
title: Configure a repository and install and remove packages
domain: software
competency: sw-rpm
host: cp1
minutes: 8
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Managing software with the DNF tool
    url: https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/html/managing_software_with_the_dnf_tool/index
---

## Task

A package repository has been placed on `cp1` in the directory `/opt/rhcsa/sw-rpm-01/repo`. Its packages are not signed.

1. Create the file `/etc/yum.repos.d/altair.repo` that defines a repository with the id `altair`, pointing at that directory. The repository must be enabled, and GPG signature checking must be switched off for it.
2. Install the package `quasar-tools` from that repository.
3. Remove the package `nebula-data`, which is installed on the machine now.

Leave the other repositories of the system as they are.

## Hints

### Hint 1

A `.repo` file is an INI file. The name in square brackets is the repository id. The keys you need are `name`, `baseurl`, `enabled` and `gpgcheck`. `man dnf.conf` lists them under "REPO OPTIONS" (in DNF 5: `man dnf5.conf`).

### Hint 2

A directory on the same machine is written as a URL with the `file://` scheme followed by the absolute path, which gives three slashes: `file:///opt/...`.

### Hint 3

`dnf repolist` shows whether the repository is seen. `sudo dnf install <package>` and `sudo dnf remove <package>` do the rest.

## Checks

- /etc/yum.repos.d/altair.repo defines a repository with the id altair
- The baseurl of altair is the directory /opt/rhcsa/sw-rpm-01/repo
- GPG checking is switched off for altair
- dnf lists altair as an enabled repository
- The package quasar-tools is installed
- The package nebula-data is no longer installed

## Solution

Create `/etc/yum.repos.d/altair.repo` with `sudo vim` and this content:

```ini
[altair]
name=Altair local repository
baseurl=file:///opt/rhcsa/sw-rpm-01/repo
enabled=1
gpgcheck=0
```

```bash
dnf repolist
sudo dnf install -y quasar-tools
sudo dnf remove -y nebula-data
rpm -q quasar-tools nebula-data
```

Why it works: DNF reads every file that ends in `.repo` in `/etc/yum.repos.d/`. The section name is the id you see in `dnf repolist`, and `baseurl` is the place that holds the `repodata` directory, not the directory of one package. `enabled=1` is the default, but writing it makes the intent clear and the exam task usually asks for it. `gpgcheck=0` is needed because these packages carry no signature; with `gpgcheck=1` and no key the installation is refused. For a real repository you would keep `gpgcheck=1` and add `gpgkey=`. `dnf remove` removes the package and anything that was installed only as its dependency.

Not verified on a real machine: that `rpmbuild` on the RHEL 10 family builds the two practice packages from the minimal spec in `setup.sh` (no `%prep` or `%build` section), and the exact documentation URL above.
