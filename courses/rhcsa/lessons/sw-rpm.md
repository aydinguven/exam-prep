---
id: sw-rpm
title: RPM repositories and packages
domain: software
competency: sw-rpm
order: 1
minutes: 20
---

## The idea

Software on RHEL comes as **RPM packages**: one file that holds the programs, their configuration files, documentation and a list of what else the package needs. A **repository** is a directory (on a web server or on disk) with packages and an index of them in a subdirectory called `repodata`.

Two tools work with packages. `rpm` handles single packages and answers questions about what is installed. `dnf` sits on top of it: it reads the repositories, works out the dependencies and downloads and installs everything in one go. Use `dnf` to install and remove, `rpm` to ask questions.

At the exam the first software task is usually "configure this repository". Until that works you cannot install anything, so do it early.

## Configure a repository

DNF reads every file that ends in `.repo` in `/etc/yum.repos.d/`. Write the file by hand:

```ini
[try-apps]
name=Try applications
baseurl=http://server.example.com/repo/AppStream
enabled=1
gpgcheck=0
```

| Line | Meaning |
|---|---|
| `[try-apps]` | The repository id, shown by `dnf repolist`. No spaces. |
| `name` | Free text. |
| `baseurl` | The location that contains `repodata/`. `http://`, `https://` or `file:///path` for a local directory. |
| `enabled` | `1` uses it, `0` keeps the definition but ignores it. |
| `gpgcheck` | `1` verifies the package signatures and then needs a key. `0` switches the check off. |
| `gpgkey` | Where the public key is, for example `file:///etc/pki/rpm-gpg/RPM-GPG-KEY-...`. |

One file can hold several sections. A task with two repositories (BaseOS and AppStream is the usual pair) needs two sections with two ids.

```bash
dnf repolist                       # enabled repositories
dnf repolist --all                 # disabled ones too
dnf repoinfo try-apps              # url, number of packages
sudo dnf clean all                 # forget cached metadata after a change
dnf --repo try-apps list --available
```

There is also `dnf config-manager`, which can write the file for you, but its syntax differs between DNF 4 and DNF 5 and it may not be installed. Check `man dnf-config-manager` before relying on it. Writing the file by hand always works.

## Install, update and remove

```bash
dnf search chrony                  # find a package by name or summary
dnf info chrony                    # version, repository, description
sudo dnf install -y chrony         # -y answers yes
sudo dnf install -y ./tool-1.0.rpm # a local file, dependencies from the repositories
sudo dnf upgrade -y chrony         # newest version of one package
sudo dnf upgrade -y                # everything
sudo dnf remove -y chrony
dnf provides /usr/bin/semanage     # which package ships this file
dnf provides '*/semanage'          # when you do not know the directory
dnf list --installed
dnf history                        # past transactions
sudo dnf history undo 12           # revert transaction 12
```

`dnf provides` is the answer to "command not found": it searches the file lists of all repositories, installed or not.

## Ask rpm

```bash
rpm -q chrony                      # is it installed, and which version
rpm -qa | grep -i chrony           # search all installed packages
rpm -qi chrony                     # information
rpm -ql chrony                     # every file of the package
rpm -qc chrony                     # only its configuration files
rpm -qd chrony                     # only its documentation
rpm -qf /etc/chrony.conf           # which installed package owns this file
rpm -qpl ./tool-1.0.rpm            # list the files of a package file
sudo rpm --import /etc/pki/rpm-gpg/RPM-GPG-KEY-example
```

`-q` is query. Add `-p` to ask a package file instead of the database of installed packages. `rpm -qc` is the fastest way to find the configuration file of a service you have never used.

## When it does not work

| Symptom | Cause | Fix |
|---|---|---|
| `Cannot download repomd.xml` or `Failed to download metadata` | `baseurl` is wrong or does not contain `repodata/` | Correct the URL. Test with `curl -I <baseurl>/repodata/repomd.xml` or `ls` for a `file://` path. |
| The repository is missing from `dnf repolist` | `enabled=0`, or the file name does not end in `.repo` | Fix and look at `dnf repolist --all`. |
| Package is not signed, or a key cannot be found | `gpgcheck=1` without a usable `gpgkey` | Add `gpgkey=`, or set `gpgcheck=0` if the task allows it. |
| `No match for argument` | Wrong package name, or the repository that has it is not enabled | `dnf search`, `dnf provides`. |
| Old state after you repaired the file | Cached metadata | `sudo dnf clean all`. |
| A repository fails without any message | `skip_if_unavailable=1` in its section | Query it alone: `dnf --repo <id> list --available`. |

## Exam traps

- `baseurl=file://opt/repo` has too few slashes. It is `file://` plus `/opt/repo`, so three.
- The option is `gpgcheck`, not `gpgcheckk` or `gpg_check`. DNF may ignore an unknown option without stopping, so read your file once more.
- `baseurl` points at the directory above `repodata`, not at `repodata` itself and not at a single package.
- RHEL 10 has no module streams. Ignore `dnf module` in older study guides.
- `rpm -i` does not fetch dependencies. Install with `dnf`.
- A repository you defined must still work after a reboot. A `.repo` file does, an option on the command line does not.
- After the repository works, install one small package to prove it.

## Find it on the system

- `man dnf.conf`: the section on repository options lists `baseurl`, `enabled`, `gpgcheck`, `gpgkey`. On some versions the page is also reachable as `man yum.conf`.
- `man dnf` for the commands, `dnf install --help` for a short list.
- `man rpm`, search `/QUERY OPTIONS`.
- The existing files in `/etc/yum.repos.d/` are working examples to copy from.

## Try it

On `cp1`, as `student`. `tree` stands for any small package that is not installed yet.

```bash
ls /etc/yum.repos.d/
dnf repolist
sudo tee /etc/yum.repos.d/try-apps.repo <<'EOF'
[try-apps]
name=Try applications
baseurl=file:///opt/try-apps
enabled=0
gpgcheck=0
EOF
dnf repolist --all | grep try-apps   # listed as disabled
sudo rm /etc/yum.repos.d/try-apps.repo

dnf info tree
sudo dnf install -y tree
rpm -ql tree
rpm -qf /usr/bin/tree
dnf provides /usr/bin/tree
sudo dnf remove -y tree
dnf history | head -n 5
```

Then do the tasks for this topic.
