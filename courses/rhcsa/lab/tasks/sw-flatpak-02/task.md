---
id: sw-flatpak-02
title: Add, disable and delete Flatpak remotes
domain: software
competency: sw-flatpak
host: cp1
minutes: 6
difficulty: 1
kind: build
snapshot: false
---

## Task

On `cp1` two Flatpak repositories ("remotes") named `emerald` and `obsidian` are configured system-wide. Tidy up the configuration. No application has to be installed.

1. Add a **system-wide** remote named `turquoise` from the description file `https://dl.flathub.org/repo/flathub.flatpakrepo`. Its title must be `Turquoise Apps`. It must not be added to the personal configuration of any user.
2. The remote `obsidian` must stay configured, but **disabled**.
3. The remote `emerald` must no longer exist.

Leave any other remote of the system as it is.

## Hints

### Hint 1

`flatpak remotes` lists the remotes; with `--show-disabled` also the disabled ones, and `--columns=name,title,url,options` chooses what is shown. The subcommands that change remotes all start with `remote-`: see `flatpak --help`.

### Hint 2

Run the commands with `sudo` and without `--user`: that is the system-wide installation. `man flatpak-remote-modify` lists what can be changed on an existing remote, including its title and whether it is enabled.

### Hint 3

`flatpak remote-add <name> <url of the .flatpakrepo file>`, `flatpak remote-modify --title="..." <name>`, `flatpak remote-modify --disable <name>`, `flatpak remote-delete <name>`.

## Checks

- turquoise is a system-wide remote that points at dl.flathub.org and is not a user remote
- The title of turquoise is Turquoise Apps
- The remote obsidian still exists and is disabled
- The remote emerald no longer exists

## Solution

This needs internet access: `remote-add` downloads the `.flatpakrepo` file.

```bash
flatpak remotes --show-disabled --columns=name,title,url,options
sudo flatpak remote-add turquoise https://dl.flathub.org/repo/flathub.flatpakrepo
sudo flatpak remote-modify --title="Turquoise Apps" turquoise
sudo flatpak remote-modify --disable obsidian
sudo flatpak remote-delete emerald
flatpak remotes --show-disabled --columns=name,title,url,options
```

Why it works: a remote is a named entry in the configuration of one Flatpak installation. Run as root without `--user`, the commands work on the system installation in `/var/lib/flatpak`, which every user sees; with `--user` they would change `~/.local/share/flatpak` of one account only. The `.flatpakrepo` file carries the URL, the signing key and a default title; `remote-modify` changes single properties afterwards, so setting the title there works whatever the file says. A disabled remote keeps its configuration but is not used for searching, installing or updating, and `flatpak remotes` hides it unless you add `--show-disabled`. `remote-delete` refuses when applications from that remote are still installed, unless you uninstall them first or add `--force`.

Not verified on a real machine: whether `flatpak remote-add --title="Turquoise Apps" ...` alone keeps that title when the `.flatpakrepo` file has its own (the Solution therefore sets it with `remote-modify`); whether Flatpak accepts several remotes with the same URL, which both `setup.sh` and this task rely on; and that `flatpak remotes --columns=...` prints bare tab-separated rows when piped, which the checks rely on.
