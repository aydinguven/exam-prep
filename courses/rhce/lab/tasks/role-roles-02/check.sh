#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

BOTH='for n in w1 w2; do on_node "$n" "$1" || exit 1; done'
P="cd ~/rhce/role-roles-02"

check "requirements.yml names the tarball as the source of a role called antimony" as_user "$P && python3 -c \"import yaml; r = yaml.safe_load(open('requirements.yml')); r = r.get('roles', []) if isinstance(r, dict) else r; assert any(e.get('name') == 'antimony' and 'antimony-1.0.0.tar.gz' in str(e.get('src')) for e in r)\""
check "The role is installed in roles/antimony in the project folder" as_user "$P && [ -f roles/antimony/tasks/main.yml ] && [ -f roles/antimony/meta/main.yml ]"
check "plating.yml passes the syntax check" as_user "$P && ansible-playbook --syntax-check plating.yml"
check "/etc/motd.d/antimony on both nodes holds the line Antimony lab node" bash -c "$BOTH" _ 'grep -qx "Antimony lab node" /etc/motd.d/antimony'
check "TCP port 8977 has the SELinux type http_cache_port_t on both nodes" bash -c "$BOTH" _ 'semanage port -l | grep -E "^http_cache_port_t +tcp " | grep -qw 8977'
