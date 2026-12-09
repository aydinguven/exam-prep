---
id: sw-flatpak-01
title: Add the Flathub remote and install an application system-wide
domain: software
competency: sw-flatpak
host: cp1
minutes: 12
difficulty: 1
kind: build
snapshot: false
---

## Task

On `cp1`, Flatpak is installed but no repository (Flatpak calls it a "remote") is configured.

1. Add the Flathub repository as a **system-wide** remote named `flathub`. Its description file is `https://dl.flathub.org/repo/flathub.flatpakrepo`.
2. Install the application `io.mpv.Mpv` (the mpv media player) from that remote, **system-wide**, so that every user of the machine has it.

The installation downloads the application and the runtime it needs: several hundred MB in total. Let it finish; it can take a few minutes.

## Hints

### Hint 1

`flatpak remotes` lists the configured remotes and `flatpak remote-add` adds one from a `.flatpakrepo` URL. `man flatpak-remote-add` has an example at the end.

### Hint 2

Flatpak has two places to install to: the system (`--system`, the default, needs root) and one user's home (`--user`). Run the commands with `sudo` and without `--user`.

### Hint 3

`sudo flatpak install <remote> <application-id>` asks to confirm the runtime; `-y` answers yes. `flatpak list --app` shows the result.

## Checks

- A system-wide Flatpak remote named flathub exists
- The remote flathub points at dl.flathub.org
- The application io.mpv.Mpv is installed system-wide
- io.mpv.Mpv was installed from the remote flathub

## Solution

```bash
flatpak remotes
sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
flatpak remotes --columns=name,url,options
sudo flatpak install -y flathub io.mpv.Mpv
flatpak list --app --columns=application,origin,installation
```

To remove it again later: `sudo flatpak uninstall -y io.mpv.Mpv`, then `sudo flatpak uninstall -y --unused` for the runtime, and `sudo flatpak remote-delete flathub` for the remote.

Why it works: a Flatpak application does not use the libraries of the system. It names a runtime (here `org.freedesktop.Platform`) that holds them, and Flatpak installs that runtime with the first application that needs it. That is why a 100 MB application turns into a download of several hundred MB, and why a second application on the same runtime is much smaller. This application was chosen because it sits on the smallest common runtime; applications built on the GNOME or KDE runtimes download more. `remote-add` stores the remote in `/var/lib/flatpak` when run as root without `--user`, and applications installed that way are available to every user. With `--user` both would land in `~/.local/share/flatpak` of one account, which is not what "system-wide" means. Applications are named by a reverse-DNS id, and `flatpak search <word>` finds the id when you only know the name.

Not verified on a real machine: the size and duration of the download on the lab VMs, and that `flatpak remotes` and `flatpak list` with `--columns` print bare tab-separated rows when piped, which the checks rely on. The application id and its runtime (`org.freedesktop.Platform`, application download about 100 MB) were read from the Flathub catalogue on 2026-12-09.
