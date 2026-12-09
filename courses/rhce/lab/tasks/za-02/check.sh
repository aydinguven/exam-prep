#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

BOTH='for n in w1 w2; do on_node "$n" "$1" || exit 1; done'
P="cd ~/rhce/exam-a"
SSH="ssh -n -i ~/rhce/exam-a/wren_key -o BatchMode=yes -o IdentitiesOnly=yes -o StrictHostKeyChecking=no -o ConnectTimeout=8"

check "wren.yml passes the syntax check" as_user "$P && ansible-playbook --syntax-check wren.yml"
check "The ed25519 key pair wren_key and wren_key.pub is in the project directory" as_user "$P && [ -f wren_key ] && ssh-keygen -l -f wren_key.pub | grep -q ED25519"
check "The user wren exists on w1 and w2 with the comment Automation account and not on cp1" bash -c "$BOTH && ! id wren" _ '[ "$(getent passwd wren | cut -d: -f5)" = "Automation account" ]'
check "/etc/sudoers.d/wren on w1 and w2 is valid, belongs to root and has mode 0440" bash -c "$BOTH" _ 'visudo -cf /etc/sudoers.d/wren && [ "$(stat -c %U:%a /etc/sudoers.d/wren)" = root:440 ]'
check "wren logs in on w1 with the key and runs sudo without a password" as_user "$SSH wren@w1 sudo -n true"
check "wren logs in on w2 with the key and runs sudo without a password" as_user "$SSH wren@w2 sudo -n true"