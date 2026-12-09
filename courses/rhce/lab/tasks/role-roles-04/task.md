---
id: role-roles-04
title: Install a balancer role and put it in front of two web backends
domain: roles
competency: role-roles
host: cp1
minutes: 25
difficulty: 3
kind: build
snapshot: false
docs:
  - label: Installing roles from a requirements file
    url: https://docs.ansible.com/ansible/latest/galaxy/user_guide.html
  - label: ansible.builtin.systemd_service module
    url: https://docs.ansible.com/ansible/latest/collections/ansible/builtin/systemd_service_module.html
---

## Task

Work on `cp1` in `/home/student/rhce/role-roles-04`. The folder holds an `ansible.cfg` and an `inventory` with the groups `backends` (both managed nodes) and `balancers` (`cp1` itself). A load balancer role is waiting as a tarball: `/opt/rhce/role-roles-04/anise-haproxy-1.2.0.tar.gz`.

1. Create `requirements.yml` and use it to install the role from the tarball into the directory `roles` of the project folder, under the name `anise`.
2. Create the playbook `balancer.yml` with this result:
   - On hosts in `backends`:
     - `/srv/anise-web/index.html` contains one line: the name of the host in the inventory.
     - A systemd service `anise-web` serves the directory `/srv/anise-web` over HTTP on TCP port `18081` with the web server built into Python (`/usr/bin/python3 -m http.server`). It is running and starts at boot.
     - The firewall allows `18081/tcp`, now and after a reboot.
   - On hosts in `balancers`: the role `anise` is applied. The balancer listens on TCP port `18080` and distributes the requests over all hosts of the group `backends` on port `18081`.
3. Run the playbook. Repeated requests to `http://cp1:18080/` must be answered by `w1` and `w2` in turn.

Do not install `httpd` or `nginx`, and do not change the role.

## Hints

### Hint 1

Install the role first (`ansible-galaxy role install -r requirements.yml -p roles`) and read `roles/anise/README.md` and `roles/anise/defaults/main.yml`. They tell you the two variables the role takes and what an entry of the backend list looks like.

### Hint 2

A systemd service is a unit file in `/etc/systemd/system/` plus a reload of systemd. Write the unit with `ansible.builtin.copy` and `content:`; `ansible.builtin.systemd_service` has `daemon_reload: true` next to `state` and `enabled`. The command for the unit is `/usr/bin/python3 -m http.server 18081 --directory /srv/anise-web`.

### Hint 3

Two plays: `hosts: backends` with the tasks, then `hosts: balancers` with `roles:`. The backend list goes under `vars:` of the role entry, one mapping per backend. A port goes into the firewall with `ansible.posix.firewalld` and `port: 18081/tcp`.

## Checks

- requirements.yml names the tarball as the source of a role called anise
- The role is installed in roles/anise in the project folder
- balancer.yml passes the syntax check
- The service anise-web is running and enabled on both backends
- The firewall on both backends allows 18081/tcp now and permanently
- Each backend answers on port 18081 with its own host name
- haproxy is running and enabled on cp1
- Six requests to port 18080 on cp1 are answered by both w1 and w2

## Solution

`requirements.yml`:

```yaml
---
- src: /opt/rhce/role-roles-04/anise-haproxy-1.2.0.tar.gz
  name: anise
```

```bash
cd ~/rhce/role-roles-04
ansible-galaxy role install -r requirements.yml -p roles
ansible-galaxy role list -p roles
less roles/anise/README.md
```

`balancer.yml`:

```yaml
---
- name: Web backends
  hosts: backends
  tasks:
    - name: Create the web directory
      ansible.builtin.file:
        path: /srv/anise-web
        state: directory
        mode: "0755"

    - name: Publish the page
      ansible.builtin.copy:
        content: "{{ inventory_hostname }}\n"
        dest: /srv/anise-web/index.html
        mode: "0644"

    - name: Install the unit file
      ansible.builtin.copy:
        dest: /etc/systemd/system/anise-web.service
        mode: "0644"
        content: |
          [Unit]
          Description=Anise backend web server
          After=network-online.target

          [Service]
          User=nobody
          ExecStart=/usr/bin/python3 -m http.server 18081 --directory /srv/anise-web
          Restart=on-failure

          [Install]
          WantedBy=multi-user.target

    - name: Start the web server now and at boot
      ansible.builtin.systemd_service:
        name: anise-web
        daemon_reload: true
        state: started
        enabled: true

    - name: Open the firewall for the backend port
      ansible.posix.firewalld:
        port: 18081/tcp
        state: enabled
        permanent: true
        immediate: true

- name: Load balancer
  hosts: balancers
  roles:
    - role: anise
      vars:
        anise_listen_port: 18080
        anise_backends:
          - name: w1
            address: w1
            port: 18081
          - name: w2
            address: w2
            port: 18081
```

```bash
ansible-playbook --syntax-check balancer.yml
ansible-playbook balancer.yml
curl http://cp1:18080/
curl http://cp1:18080/
```

Why it works: `name` in `requirements.yml` decides the directory the role is unpacked into, and therefore the name used in the playbook; the name inside the tarball (`anise-haproxy`) no longer matters. The plays run in order, so the backends answer before the balancer starts. A unit file under `/etc/systemd/system` is only known to systemd after a reload, which `daemon_reload: true` does before the start. The role installs `haproxy`, writes `/etc/haproxy/haproxy.cfg` from its template with one `server` line per entry of `anise_backends`, and starts the service; round robin then sends each new request to the next backend. SELinux matters twice: `haproxy` may by default only listen on and connect to ports labelled as web ports, and 18080 and 18081 are not, so the role switches the boolean `haproxy_connect_any` on (read its `tasks/main.yml`). The Python web server is started by systemd from `/usr/bin/python3` and is not confined, so it may use port 18081 as it is. The balancer host is `cp1` with `ansible_connection=local`: the role runs there without SSH. The check asks the balancer on `cp1` itself, so no firewall port is needed on `cp1`.

Not verified on a real machine: that `haproxy_connect_any` allows haproxy to listen on port 18080 as well as to connect to 18081 (if haproxy fails to start with a "cannot bind socket" error, label the port instead: `semanage port -a -t http_port_t -p tcp 18080`); that the package `haproxy` in the RHEL 10 family accepts the role's short configuration; that `python3 -m http.server` runs as `nobody` under systemd without further settings; that `ansible-galaxy role install` accepts a plain local path to a `.tar.gz` as `src` (otherwise use `file:///opt/rhce/role-roles-04/anise-haproxy-1.2.0.tar.gz`).
