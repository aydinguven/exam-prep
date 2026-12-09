#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

BOTH='for n in w1 w2; do on_node "$n" "$1" || exit 1; done'
P="cd ~/rhce/cont-vault-02"

check "vault-new.txt holds the new vault password and has mode 0600" as_user "$P && [ \"\$(cat vault-new.txt)\" = cumin-new-88 ] && [ \"\$(stat -c %a vault-new.txt)\" = 600 ]"
check "vars/cumin.yml is still encrypted with Ansible Vault" as_user "$P && head -n 1 vars/cumin.yml | grep -q '^.ANSIBLE_VAULT;'"
check "vars/cumin.yml opens with vault-new.txt and holds cumin_token second-harvest and cumin_owner kitchen" as_user 'cd ~/rhce/cont-vault-02 && v="$(ansible-vault view --vault-password-file vault-new.txt vars/cumin.yml)" && echo "$v" | grep -Eq "^cumin_token:[[:space:]]*.?second-harvest.?[[:space:]]*$" && echo "$v" | grep -Eq "^cumin_owner:[[:space:]]*.?kitchen.?[[:space:]]*$"'
check "The old vault password no longer opens vars/cumin.yml" as_user 'cd ~/rhce/cont-vault-02 && head -n 1 vars/cumin.yml | grep -q "^.ANSIBLE_VAULT;" && f="$(mktemp)" && echo cumin-old-41 >"$f" && { ansible-vault view --vault-password-file "$f" vars/cumin.yml >/dev/null 2>&1; rc=$?; rm -f "$f"; [ "$rc" -ne 0 ]; }'
check "The new token appears in no file of the project folder in clear text" as_user "$P && ! grep -rqs 'second-harvest' ."
check "cumin.yml passes the syntax check with vault-new.txt" as_user "$P && ansible-playbook --syntax-check --vault-password-file vault-new.txt cumin.yml"
check "/etc/cumin-token.conf on both nodes holds token=second-harvest and owner=kitchen" bash -c "$BOTH" _ 'grep -qx "token=second-harvest" /etc/cumin-token.conf && grep -qx "owner=kitchen" /etc/cumin-token.conf'
