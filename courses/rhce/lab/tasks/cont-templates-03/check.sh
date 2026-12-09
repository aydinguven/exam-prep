#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

P="cd ~/rhce/cont-templates-03"
ALL='for n in cp1 w1 w2; do on_node "$n" "$1" || exit 1; done'

check "nutmeg.yml passes the syntax check" as_user "$P && ansible-playbook --syntax-check nutmeg.yml"
check "templates/nutmeg-issue.j2 holds all three texts and no host name" as_user "$P && grep -q 'Development' templates/nutmeg-issue.j2 && grep -q 'Test' templates/nutmeg-issue.j2 && grep -q 'Production' templates/nutmeg-issue.j2 && ! grep -Eqw 'cp1|w1|w2' templates/nutmeg-issue.j2"
check "nutmeg.yml contains no host name" as_user "$P && [ -f nutmeg.yml ] && ! grep -Eqw 'cp1|w1|w2' nutmeg.yml"
check "/etc/nutmeg-issue on the dev host (cp1) is the single line Development" on_node cp1 "[ \"\$(cat /etc/nutmeg-issue)\" = Development ]"
check "/etc/nutmeg-issue on the test host (w1) is the single line Test" on_node w1 "[ \"\$(cat /etc/nutmeg-issue)\" = Test ]"
check "/etc/nutmeg-issue on the prod host (w2) is the single line Production" on_node w2 "[ \"\$(cat /etc/nutmeg-issue)\" = Production ]"
check "The file is owned by root and has mode 0644 on all three hosts" bash -c "$ALL" _ '[ "$(stat -c "%U %a" /etc/nutmeg-issue)" = "root 644" ]'
