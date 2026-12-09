#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/fs-local-02/reset.sh"

BASE=/opt/rhcsa/fs-local-02/aspen

groupadd aspen_staff
useradd -m -G aspen_staff aspen

mkdir -p "$BASE/docs" "$BASE/inbox"
chmod a+rx /opt/rhcsa /opt/rhcsa/fs-local-02
echo "aspen team notes: the grove survey is due on Friday." >"$BASE/docs/notes.txt"

# The intended state.
chown -R root:aspen_staff "$BASE"
chmod 750 "$BASE" "$BASE/docs"
chmod 640 "$BASE/docs/notes.txt"
chmod 770 "$BASE/inbox"

# Fault 1: the group may list docs but not enter it.
chmod 740 "$BASE/docs"
# Fault 2: inbox belongs to the wrong group.
chgrp root "$BASE/inbox"

echo "Ready. The user aspen cannot use /opt/rhcsa/fs-local-02/aspen as intended."
