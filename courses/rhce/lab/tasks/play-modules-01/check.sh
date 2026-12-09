#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "web.yml passes the syntax check" as_user "cd ~/rhce/play-modules-01 && ansible-playbook --syntax-check web.yml"
check "httpd is installed on the web host" on_node w1 "rpm -q httpd"
check "httpd is running and enabled on the web host" on_node w1 "systemctl is-active httpd && systemctl is-enabled httpd"
check "index.html on the web host holds the line Served by Ansible" on_node w1 "grep -qx 'Served by Ansible' /var/www/html/index.html"
check "The firewall on the web host allows http now and permanently" on_node w1 "firewall-cmd --query-service=http && firewall-cmd --permanent --query-service=http"
check "The db host has no index.html from this playbook" on_node w2 "! grep -qs 'Served by Ansible' /var/www/html/index.html"
