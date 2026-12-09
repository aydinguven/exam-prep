#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

BOTH='for n in w1 w2; do on_node "$n" "$1" || exit 1; done'
P="cd ~/rhce/role-roles-04"

check "requirements.yml names the tarball as the source of a role called anise" as_user "$P && python3 -c \"import yaml; r = yaml.safe_load(open('requirements.yml')); r = r.get('roles', []) if isinstance(r, dict) else r; assert any(e.get('name') == 'anise' and 'anise-haproxy-1.2.0.tar.gz' in str(e.get('src')) for e in r)\""
check "The role is installed in roles/anise in the project folder" as_user "$P && [ -f roles/anise/tasks/main.yml ] && [ -f roles/anise/templates/haproxy.cfg.j2 ]"
check "balancer.yml passes the syntax check" as_user "$P && ansible-playbook --syntax-check balancer.yml"
check "The service anise-web is running and enabled on both backends" bash -c "$BOTH" _ 'systemctl is-active -q anise-web && systemctl is-enabled -q anise-web'
check "The firewall on both backends allows 18081/tcp now and permanently" bash -c "$BOTH" _ 'firewall-cmd --query-port=18081/tcp && firewall-cmd --permanent --query-port=18081/tcp'
check "Each backend answers on port 18081 with its own host name" bash -c 'for n in w1 w2; do [ "$(curl -s --max-time 5 "http://$n:18081/")" = "$n" ] || exit 1; done'
check "haproxy is running and enabled on cp1" bash -c 'systemctl is-active -q haproxy && systemctl is-enabled -q haproxy'
check "Six requests to port 18080 on cp1 are answered by both w1 and w2" bash -c 'out="$(for i in 1 2 3 4 5 6; do curl -s --max-time 5 http://127.0.0.1:18080/; done)"; echo "$out" | grep -qx w1 && echo "$out" | grep -qx w2'
