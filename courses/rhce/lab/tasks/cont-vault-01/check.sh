#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

BOTH='for n in w1 w2; do on_node "$n" "$1" || exit 1; done'
P="cd ~/rhce/cont-vault-01"

check "vault-pass.txt exists with mode 0600" as_user "$P && [ -f vault-pass.txt ] && [ \"\$(stat -c %a vault-pass.txt)\" = 600 ]"
check "The first line of secrets.yml shows that the file is encrypted with Ansible Vault" as_user "$P && head -n 1 secrets.yml | grep -q '^.ANSIBLE_VAULT;'"
check "secrets.yml opens with the password in vault-pass.txt and defines lithium_password" as_user "$P && ansible-vault view --vault-password-file vault-pass.txt secrets.yml | grep -q '^lithium_password:'"
check "users.yml passes the syntax check with the vault password file" as_user "$P && ansible-playbook --syntax-check --vault-password-file vault-pass.txt users.yml"
check "The clear-text password appears in no file of the project folder" as_user "$P && ! grep -rqs 'Smelt-4-Lab' ."
check "The user lithium exists on both nodes" bash -c "$BOTH" _ 'id lithium'
check "lithium has a SHA-512 password hash on both nodes and the account is not locked" bash -c "$BOTH" _ 'getent shadow lithium | cut -d: -f2 | grep -q "^[$]6[$]"'
