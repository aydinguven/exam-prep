#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

BOTH='for n in w1 w2; do on_node "$n" "$1" || exit 1; done'
P="cd ~/rhce/role-collections-01"

check "requirements.yml lists the tarball gallium-tools-1.0.0.tar.gz under the key collections" as_user "$P && python3 -c \"import yaml; assert 'gallium-tools-1.0.0.tar.gz' in str(yaml.safe_load(open('requirements.yml'))['collections'])\""
check "The collection gallium.tools is installed under collections in the project folder" as_user "$P && [ -f collections/ansible_collections/gallium/tools/MANIFEST.json ]"
check "gallium.yml passes the syntax check" as_user "$P && ansible-playbook --syntax-check gallium.yml"
check "gallium.yml refers to the role by its full name gallium.tools.stamp" as_user "$P && grep -q 'gallium\.tools\.stamp' gallium.yml"
check "/etc/gallium-stamp on both nodes holds the line stamp=forged" bash -c "$BOTH" _ 'grep -qx stamp=forged /etc/gallium-stamp'
