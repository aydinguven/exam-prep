---
id: sw-flatpak
title: Flatpak repositories and packages
domain: software
competency: sw-flatpak
order: 2
minutes: 15
---

## The idea

Flatpak is a second way to install software, next to RPM. It is new in the RHEL 10 exam objectives. An RPM package uses the libraries of the system. A Flatpak **application** brings its own world: it runs in a sandbox and uses a **runtime**, a separate bundle of libraries that several applications share. That makes an application independent of the RHEL version, at the price of large downloads.

The words to know:

| Word | Meaning |
|---|---|
| Remote | A Flatpak repository. The same idea as a DNF repository. |
| Application id | The name of an application in reverse-DNS form, for example `org.gnome.Calculator`. |
| Runtime | The shared libraries an application needs. Installed automatically with the first application that uses it. |
| Installation | Where things are stored: **system** (for all users, in `/var/lib/flatpak`) or **user** (one account, in `~/.local/share/flatpak`). |

System is the default. The option `--user` switches a command to the per-user installation, and `--system` says the default out loud. A remote added for the system is not visible to `--user` commands and the other way round.

## Add and inspect a remote

A remote is normally described by a `.flatpakrepo` file: a small text file with the URL and the signing key of the repository. `remote-add` takes a name of your choice and the location of that file.

```bash
flatpak remotes                                # what is configured now
sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
flatpak remotes --show-details                 # name, URL, options
flatpak remote-ls flathub --app                # applications the remote offers
flatpak remote-info flathub org.gnome.Calculator
sudo flatpak remote-modify --disable flathub   # keep it but do not use it
sudo flatpak remote-modify --enable flathub
sudo flatpak remote-delete flathub             # remove the remote
```

`--if-not-exists` makes the command succeed when a remote of that name is already there, so it is safe to repeat. For a single user: `flatpak remote-add --user ...` without `sudo`.

Red Hat has its own remote for RHEL, whose description file is `https://flatpaks.redhat.io/rhel.flatpakrepo`, and it asks for a Red Hat login. Both details are from the RHEL documentation as remembered, not tested here: use the URL the exam task gives you.

## Install, run and remove applications

```bash
flatpak search calculator                      # find the application id by a word
sudo flatpak install -y flathub org.gnome.Calculator
flatpak list                                   # applications and runtimes
flatpak list --app --columns=application,origin,installation
flatpak info org.gnome.Calculator              # version, runtime, origin
flatpak run org.gnome.Calculator               # start it (needs a desktop)
sudo flatpak update -y                         # update everything installed
sudo flatpak uninstall -y org.gnome.Calculator
sudo flatpak uninstall -y --unused             # runtimes nothing needs any more
```

The form is `flatpak install REMOTE APPLICATION-ID`. Without the remote, Flatpak searches all remotes and asks which match you mean, which costs time. `-y` answers every question with yes, including the one about the runtime.

Removing an application leaves its runtime behind. `uninstall --unused` cleans that up. A remote that still has applications installed from it cannot be deleted until they are gone (or with `--force`).

## System-wide or per user

Read the task for the words "system-wide", "for all users" or "for user X".

| Task says | Command form | Stored in |
|---|---|---|
| system-wide, for all users, or nothing | `sudo flatpak ...` | `/var/lib/flatpak` |
| only for one user | `flatpak --user ...` run as that user | `~/.local/share/flatpak` |

On a desktop, a system-wide `flatpak install` without `sudo` asks for the administrator password in a dialog. Over ssh there is nothing to show the dialog, so the command fails or waits. Use `sudo` for system-wide work and you never meet that problem.

## When it does not work

The messages are quoted from memory, so the exact wording may differ.

| Symptom | Cause | Fix |
|---|---|---|
| `No remote refs found` or `No remotes found` | No remote configured in this installation | `flatpak remotes`, then `remote-add`. Check you did not mix `--user` and system. |
| `Remote "x" already exists` | The name is taken | `--if-not-exists`, or `remote-delete` first. |
| Application installed but another user cannot see it | It was installed with `--user` | Uninstall it there and install it system-wide. |
| `error: Unable to load summary from remote` | Wrong URL or no network | `flatpak remotes --show-details`, test the URL with `curl -I`. |
| Authorisation error over ssh | System-wide change without `sudo` | Repeat with `sudo`. |
| `remote-delete` refuses | Applications or runtimes from the remote are installed | Uninstall them first. |

## Exam traps

- The application id is case sensitive: `org.gnome.Calculator`, not `org.gnome.calculator`.
- `flatpak list` shows runtimes too. Add `--app` to see only applications.
- `sudo flatpak --user ...` installs into the home directory of `root`. Never combine the two.
- The download of a first application includes the runtime and can be several hundred MB. Start it, and work on another task in a second terminal while it runs.
- The exam checks the result, so prove it: `flatpak remotes` shows the remote and `flatpak list --app` shows the application.
- Flatpak applications are not RPM packages. `rpm -q` and `dnf list` do not know them.

## Find it on the system

- `man flatpak` lists every subcommand.
- Each subcommand has its own page: `man flatpak-remote-add`, `man flatpak-install`, `man flatpak-uninstall`, `man flatpak-remotes`.
- `flatpak --help` and `flatpak install --help` are quicker than the man pages.
- `man flatpak-flatpakrepo` describes the `.flatpakrepo` file format. Check that this page exists on your system with `man -k flatpak`.

## Try it

On `cp1`, as `student`. This adds a remote under a practice name, looks into it and removes it again. It downloads only the index of the remote, a few MB, and installs nothing.

```bash
flatpak --version
flatpak remotes
sudo flatpak remote-add --if-not-exists try-flathub https://dl.flathub.org/repo/flathub.flatpakrepo
flatpak remotes --show-details
flatpak remote-ls try-flathub --app | head -n 10
flatpak remote-ls try-flathub --app | grep -i mpv
flatpak remote-info try-flathub io.mpv.Mpv
flatpak list
sudo flatpak remote-delete try-flathub
flatpak remotes
```

Look at the size that `remote-info` reports: that is the application alone, without its runtime.

Then do the task for this topic.
