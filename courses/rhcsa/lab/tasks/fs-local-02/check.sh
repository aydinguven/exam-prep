#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export BASE=/opt/rhcsa/fs-local-02/aspen

check "aspen can read /opt/rhcsa/fs-local-02/aspen/docs/notes.txt" bash -c 'runuser -u aspen -- cat "$BASE/docs/notes.txt" | grep -q "aspen team notes"'
check "aspen can create and delete a file in /opt/rhcsa/fs-local-02/aspen/inbox" bash -c 'runuser -u aspen -- touch "$BASE/inbox/.rhcsa-probe" && runuser -u aspen -- rm -f "$BASE/inbox/.rhcsa-probe" && [ ! -e "$BASE/inbox/.rhcsa-probe" ]'
check "Nothing in the tree has permissions for others" bash -c '[ -d "$BASE" ] && [ -z "$(find "$BASE" -path "$BASE/inbox/*" -prune -o -perm /007 -print)" ]'
check "The existing files and directories are still owned by root" bash -c '[ -f "$BASE/docs/notes.txt" ] && [ -d "$BASE/inbox" ] && [ -z "$(find "$BASE" "$BASE/docs" "$BASE/docs/notes.txt" "$BASE/inbox" -maxdepth 0 ! -user root)" ]'
check "aspen is still a member of aspen and aspen_staff only" bash -c '[ "$(id -Gn aspen | tr " " "\n" | sort | tr "\n" " ")" = "aspen aspen_staff " ]'
