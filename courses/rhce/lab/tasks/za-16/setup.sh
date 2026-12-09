#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/za-16/reset.sh"

DIR="/home/$LAB_USER/rhce/exam-a"
mkdir -p "$DIR"
chown "$LAB_USER": "/home/$LAB_USER/rhce" "$DIR"

# The cron module needs the crontab command on the host. dnf takes a lock, and other setups of
# the exam may hold it at this moment, so try twice. cronie stays installed.
# Then the account the job is for and the directory to archive, with the host's name in a file.
for node in w1 w2; do
  on_node "$node" "dnf -y -q install cronie >/dev/null || { sleep 20; dnf -y -q install cronie >/dev/null; }"
  on_node "$node" "systemctl enable --now crond >/dev/null 2>&1 || true"
  on_node "$node" "id dunlin >/dev/null 2>&1 || useradd -u 3141 -c 'Dunlin operator' dunlin"
  on_node "$node" "mkdir -p /srv/dunlin/data && echo node=$node >/srv/dunlin/data/host.txt && echo 'dunlin field notes' >/srv/dunlin/data/notes.txt && chmod -R a+rX /srv/dunlin"
done
echo "Ready. Work in $DIR."
