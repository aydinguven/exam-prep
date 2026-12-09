#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "turquoise is a system-wide remote that points at dl.flathub.org and is not a user remote" bash -c 'flatpak remotes --system --show-disabled --columns=name,url | grep -E "^turquoise[[:space:]]" | grep -q "dl\.flathub\.org" && ! as_user "flatpak remotes --user --show-disabled --columns=name" | grep -qx turquoise'
check "The title of turquoise is Turquoise Apps" bash -c 'flatpak remotes --system --show-disabled --columns=name,title | grep -Eq "^turquoise[[:space:]]+Turquoise Apps[[:space:]]*\$"'
check "The remote obsidian still exists and is disabled" bash -c 'flatpak remotes --system --show-disabled --columns=name | grep -qx obsidian && ! flatpak remotes --system --columns=name | grep -qx obsidian'
check "The remote emerald no longer exists" bash -c 'flatpak remotes --system --show-disabled --columns=name | grep -qx obsidian && ! flatpak remotes --system --show-disabled --columns=name | grep -qx emerald'
