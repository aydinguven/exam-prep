#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Start clean, then create the input files the checks feed to the user's script, and the
# output they expect (root only).
bash "$LAB_DIR/tasks/sh-scripts-02/reset.sh"

D=/opt/rhcsa/sh-scripts-02
E=/root/rhcsa-backup/sh-scripts-02
mkdir -p "$D" "$E"
chmod 700 /root/rhcsa-backup "$E"

printf 'root\n%s\nantares-ghost\nnobody\n' "$LAB_USER" >"$D/crew.txt"
printf 'antares-ghost\nantares-shade\n' >"$D/strangers.txt"

# expected <input file> <output file>: what a correct script prints for that input.
expected() {
  local u l found=0 missing=0
  while read -r u; do
    if l="$(getent passwd "$u")"; then
      echo "$u: uid=$(echo "$l" | cut -d: -f3) shell=$(echo "$l" | cut -d: -f7)"
      found=$((found + 1))
    else
      echo "$u: no such user"
      missing=$((missing + 1))
    fi
  done <"$1" >"$2"
  echo "found=$found missing=$missing" >>"$2"
}
expected "$D/crew.txt" "$E/crew"
expected "$D/strangers.txt" "$E/strangers"

chown -R "$LAB_USER": "$D"
echo "Ready. Write the script $D/antares.sh as $LAB_USER. Test inputs: $D/crew.txt and $D/strangers.txt."
