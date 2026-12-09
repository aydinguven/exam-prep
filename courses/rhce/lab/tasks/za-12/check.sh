#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

P="cd ~/rhce/exam-a"
VIEW="ansible-vault view --vault-password-file avocet-vault-pass avocet-vault.yml"

check "avocet-vault-pass exists with mode 0600" as_user "$P && [ -f avocet-vault-pass ] && [ \"\$(stat -c %a avocet-vault-pass)\" = 600 ]"
check "The first line of avocet-vault.yml shows that the file is encrypted with Ansible Vault" as_user "$P && head -n 1 avocet-vault.yml | grep -q '^.ANSIBLE_VAULT;'"
check "avocet-vault.yml opens with the password in avocet-vault-pass" as_user "$P && $VIEW"
check "avocet_dev_password has the value Nest-4-Devs" as_user "$P && $VIEW | grep -Eq '^avocet_dev_password: *.?Nest-4-Devs.? *\$'"
check "avocet_mgr_password has the value Roost-7-Mgrs" as_user "$P && $VIEW | grep -Eq '^avocet_mgr_password: *.?Roost-7-Mgrs.? *\$'"
check "The vault file exists and neither password appears in clear text in the project directory" as_user "$P && [ -f avocet-vault.yml ] && ! grep -rqs -e 'Nest-4-Devs' -e 'Roost-7-Mgrs' ."
