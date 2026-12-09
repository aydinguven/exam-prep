#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "A system-wide Flatpak remote named loire exists" bash -c 'flatpak remotes --system --columns=name | grep -qx "loire"'
check "Remote loire points at the Flathub repository" bash -c 'flatpak remotes --system --columns=name,url | grep -Eq "^loire[[:space:]]+https://dl\.flathub\.org/repo/?[[:space:]]*$"'
