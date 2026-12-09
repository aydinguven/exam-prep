#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "poplar on cp1 has an ed25519 key pair" bash -c '[ -f /home/poplar/.ssh/id_ed25519 ] && [ "$(stat -c %U /home/poplar/.ssh/id_ed25519)" = poplar ] && grep -q "^ssh-ed25519 " /home/poplar/.ssh/id_ed25519.pub'
check "poplar logs in to w1 as poplar with the key and without a password" bash -c '[ "$(runuser -l poplar -c "ssh -n -o BatchMode=yes -o ConnectTimeout=8 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o IdentitiesOnly=yes -i /home/poplar/.ssh/id_ed25519 poplar@w1 id -un" 2>/dev/null | tail -n 1)" = poplar ]'
check "A login shell of poplar on cp1 has the umask 027" bash -c '[ "$(runuser -l poplar -c umask 2>/dev/null | tail -n 1)" = 0027 ]'
check "The umask of the lab user is unchanged" bash -c '[ -s /opt/rhcsa/sec-ssh-01/lab-umask ] && [ "$(runuser -l "$LAB_USER" -c umask 2>/dev/null | tail -n 1)" = "$(cat /opt/rhcsa/sec-ssh-01/lab-umask)" ]'
