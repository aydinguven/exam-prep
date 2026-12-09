#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

P="cd ~/rhce/auto-system-03"

check "locker.yml is encrypted with Ansible Vault and no file of the project folder holds a clear-text password" as_user "$P && head -n 1 locker.yml | grep -q '^.ANSIBLE_VAULT;' && ! grep -rqs -e 'Dev-Saffron-7' -e 'Mgr-Saffron-9' ."
check "locker.yml opens with vault-pass.txt and defines saffron_dev_password and saffron_mgr_password" as_user "$P && v=\"\$(ansible-vault view --vault-password-file vault-pass.txt locker.yml)\" && echo \"\$v\" | grep -q '^saffron_dev_password:' && echo \"\$v\" | grep -q '^saffron_mgr_password:'"
check "users.yml passes the syntax check with the vault password file" as_user "$P && ansible-playbook --syntax-check --vault-password-file vault-pass.txt users.yml"
check "users.yml takes the users from vars/users.yml and does not name them itself" as_user "$P && grep -q 'saffron_users' users.yml && ! grep -Eq 'turmeric|coriander|cinnamon|vanilla|mustard' users.yml"
check "turmeric (UID 4501) and cinnamon (UID 4503) exist on the dev host and are members of saffrondev" on_node w1 "[ \"\$(id -u turmeric)\" = 4501 ] && [ \"\$(id -u cinnamon)\" = 4503 ] && id -nG turmeric | grep -qw saffrondev && id -nG cinnamon | grep -qw saffrondev"
check "coriander (UID 4502) and vanilla (UID 4504) exist on the prod host and are members of saffronmgr" on_node w2 "[ \"\$(id -u coriander)\" = 4502 ] && [ \"\$(id -u vanilla)\" = 4504 ] && id -nG coriander | grep -qw saffronmgr && id -nG vanilla | grep -qw saffronmgr"
check "turmeric and cinnamon have a SHA-512 password hash on the dev host" on_node w1 'for u in turmeric cinnamon; do getent shadow "$u" | cut -d: -f2 | grep -q "^[$]6[$]" || exit 1; done'
check "coriander and vanilla have a SHA-512 password hash on the prod host" on_node w2 'for u in coriander vanilla; do getent shadow "$u" | cut -d: -f2 | grep -q "^[$]6[$]" || exit 1; done'
check "The dev host has no coriander, vanilla or mustard" on_node w1 "! id coriander && ! id vanilla && ! id mustard"
check "The prod host has no turmeric, cinnamon or mustard" on_node w2 "! id turmeric && ! id cinnamon && ! id mustard"
