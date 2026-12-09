#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

P="cd ~/rhce/cfg-ansible-02 && python3 -c"
LOAD="import yaml; c = yaml.safe_load(open('ansible-navigator.yml'))['ansible-navigator']"

check "ansible-navigator.yml is valid YAML with the top-level key ansible-navigator" as_user "$P \"$LOAD; assert isinstance(c, dict)\""
check "The execution environment is disabled" as_user "$P \"$LOAD; assert c['execution-environment']['enabled'] is False\""
check "The mode is stdout" as_user "$P \"$LOAD; assert c['mode'] == 'stdout'\""
check "Playbook artifacts are switched off" as_user "$P \"$LOAD; assert c['playbook-artifact']['enable'] is False\""
check "The inventory entries name the file nickel-hosts" as_user "$P \"$LOAD; assert any(str(e).endswith('nickel-hosts') for e in c['ansible']['inventory']['entries'])\""
check "The log file is nickel-navigator.log in the project folder" as_user "$P \"$LOAD; assert str(c['logging']['file']).endswith('nickel-navigator.log')\""
