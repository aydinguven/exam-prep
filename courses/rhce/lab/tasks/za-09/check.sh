#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

P="cd ~/rhce/exam-a"
PY="cd ~/rhce/exam-a && python3 -c"
LOAD="import yaml; d = yaml.safe_load(open('requirements.yml'))"

check "requirements.yml lists the role tarball under the key roles with the name gannet" as_user "$PY \"$LOAD; assert any(r.get('name') == 'gannet' and 'gannet-note-1.0.0.tar.gz' in str(r.get('src')) for r in d['roles'])\""
check "requirements.yml lists the collection tarball under the key collections" as_user "$PY \"$LOAD; assert 'gannet-toolkit-1.0.0.tar.gz' in str(d['collections'])\""
check "The role is installed as roles/gannet in the project directory" as_user "$P && [ -f roles/gannet/tasks/main.yml ] && [ -f roles/gannet/defaults/main.yml ]"
check "The collection gannet.toolkit is installed under collections in the project directory" as_user "$P && [ -f collections/ansible_collections/gannet/toolkit/MANIFEST.json ]"
check "Neither the role nor the collection is installed in the home directory of the user" as_user "$P && [ -d roles/gannet ] && [ ! -e ~/.ansible/roles/gannet ] && [ ! -e ~/.ansible/collections/ansible_collections/gannet ]"
check "ansible-galaxy started in the project directory lists the role gannet and the collection gannet.toolkit" as_user "$P && ansible-galaxy role list | grep -Eq '^- gannet,' && ansible-galaxy collection list gannet.toolkit | grep -q '^gannet\.toolkit'"
