#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/role-roles-04/reset.sh"

DIR="/home/$LAB_USER/rhce/role-roles-04"
SRC="/opt/rhce/role-roles-04"
mkdir -p "$DIR"
cat >"$DIR/ansible.cfg" <<EOF
[defaults]
inventory = ./inventory
remote_user = $LAB_USER
host_key_checking = False

[privilege_escalation]
become = True
EOF
# The balancer is cp1 itself, managed without SSH. It only gets haproxy on a port of its own.
cat >"$DIR/inventory" <<'EOF'
[backends]
w1
w2

[balancers]
cp1 ansible_connection=local
EOF

# A load balancer role packed as a tarball, the way an internal server would hand it over.
B="$SRC/build/anise-haproxy"
mkdir -p "$B/tasks" "$B/defaults" "$B/handlers" "$B/templates" "$B/meta"
cat >"$B/meta/main.yml" <<'EOF'
---
galaxy_info:
  author: lab
  description: Installs haproxy and balances HTTP requests over a list of backends
  license: MIT
  min_ansible_version: "2.14"
dependencies: []
EOF
cat >"$B/README.md" <<'EOF'
# anise-haproxy

Installs haproxy and configures it as an HTTP load balancer (round robin).

## Variables

- `anise_listen_port`: the TCP port the balancer listens on. Default: 18089.
- `anise_backends`: the list of backend servers. Default: empty. Every entry is a mapping:
  - `name`: a label for the server
  - `address`: its host name or IP address
  - `port`: its TCP port

The role switches the SELinux boolean `haproxy_connect_any` on, so that haproxy may listen on
and connect to ports that are not labelled as web ports.

## Example

    - hosts: balancers
      roles:
        - role: anise-haproxy
          vars:
            anise_listen_port: 18089
            anise_backends:
              - name: one
                address: one.example.com
                port: 8000
EOF
cat >"$B/defaults/main.yml" <<'EOF'
---
anise_listen_port: 18089
anise_backends: []
EOF
cat >"$B/handlers/main.yml" <<'EOF'
---
- name: Restart haproxy
  ansible.builtin.service:
    name: haproxy
    state: restarted
EOF
cat >"$B/tasks/main.yml" <<'EOF'
---
- name: Install haproxy
  ansible.builtin.dnf:
    name: haproxy
    state: present

- name: Let haproxy use any TCP port under SELinux
  ansible.posix.seboolean:
    name: haproxy_connect_any
    state: true
    persistent: true

- name: Write the haproxy configuration
  ansible.builtin.template:
    src: haproxy.cfg.j2
    dest: /etc/haproxy/haproxy.cfg
    owner: root
    group: root
    mode: "0644"
  notify: Restart haproxy

- name: Start haproxy now and at boot
  ansible.builtin.service:
    name: haproxy
    state: started
    enabled: true
EOF
cat >"$B/templates/haproxy.cfg.j2" <<'EOF'
# Managed by the anise role
global
    user haproxy
    group haproxy
    maxconn 256

defaults
    mode http
    timeout connect 5s
    timeout client 30s
    timeout server 30s

frontend anise_in
    bind *:{{ anise_listen_port }}
    default_backend anise_out

backend anise_out
    balance roundrobin
{% for backend in anise_backends %}
    server {{ backend.name }} {{ backend.address }}:{{ backend.port }} check
{% endfor %}
EOF
tar -czf "$SRC/anise-haproxy-1.2.0.tar.gz" -C "$SRC/build" anise-haproxy
rm -rf "$SRC/build"
chown -R "$LAB_USER": "/home/$LAB_USER/rhce" "$SRC"
echo "Ready. Work in $DIR. The role tarball is $SRC/anise-haproxy-1.2.0.tar.gz."
