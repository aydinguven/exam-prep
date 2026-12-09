#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "A system-wide Flatpak remote named flathub exists" bash -c 'flatpak remotes --system --columns=name | grep -qx flathub'
check "The remote flathub points at dl.flathub.org" bash -c 'flatpak remotes --system --columns=name,url | grep "^flathub" | grep -q "dl\.flathub\.org"'
check "The application io.mpv.Mpv is installed system-wide" bash -c 'flatpak list --system --app --columns=application | grep -qx io.mpv.Mpv'
check "io.mpv.Mpv was installed from the remote flathub" bash -c 'flatpak list --system --app --columns=application,origin | grep -Eq "^io\.mpv\.Mpv\s+flathub\s*$"'
