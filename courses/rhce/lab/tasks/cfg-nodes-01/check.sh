#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

BOTH='for n in w1 w2; do on_node "$n" "$1" || exit 1; done'
SSH="ssh -n -i ~/rhce/cfg-nodes-01/cobalt_key -o BatchMode=yes -o IdentitiesOnly=yes -o StrictHostKeyChecking=no -o ConnectTimeout=8"

check "nodes.yml passes the syntax check" as_user "cd ~/rhce/cfg-nodes-01 && ansible-playbook --syntax-check nodes.yml"
check "The key pair cobalt_key and cobalt_key.pub is in the project folder" as_user "cd ~/rhce/cfg-nodes-01 && [ -f cobalt_key ] && ssh-keygen -l -f cobalt_key.pub"
check "The user cobalt exists on both nodes" bash -c "$BOTH" _ 'id cobalt'
check "/etc/sudoers.d/cobalt on both nodes is valid, belongs to root and has mode 0440" bash -c "$BOTH" _ 'visudo -cf /etc/sudoers.d/cobalt && [ "$(stat -c %U:%a /etc/sudoers.d/cobalt)" = root:440 ]'
check "cobalt logs in on w1 with the key and runs sudo without a password" as_user "$SSH cobalt@w1 sudo -n true"
check "cobalt logs in on w2 with the key and runs sudo without a password" as_user "$SSH cobalt@w2 sudo -n true"
