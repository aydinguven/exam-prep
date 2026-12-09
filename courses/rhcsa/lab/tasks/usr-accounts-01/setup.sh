#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# The task starts from nothing: remove what an earlier attempt created.
bash "$LAB_DIR/tasks/usr-accounts-01/reset.sh"

if getent group 4270 >/dev/null 2>&1 || getent passwd 4271 >/dev/null 2>&1; then
  echo "GID 4270 or UID 4271 is already in use on this machine. The task needs both to be free." >&2
  exit 1
fi
echo "Ready. The users castor, pollux and mira and the group gemini do not exist."
