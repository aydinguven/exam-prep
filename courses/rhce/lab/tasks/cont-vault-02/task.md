---
id: cont-vault-02
title: Change the password of a vault file and edit a value in it
domain: content
competency: cont-vault
host: cp1
minutes: 10
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Encrypting content with Ansible Vault
    url: https://docs.ansible.com/ansible/latest/vault_guide/vault_encrypting_content.html
  - label: ansible-vault command
    url: https://docs.ansible.com/ansible/latest/cli/ansible-vault.html
---

## Task

Work on `cp1` in `/home/student/rhce/cont-vault-02`. The folder holds an `ansible.cfg`, an `inventory` with the group `pantry` (both managed nodes), the playbook `cumin.yml` and the variable file `vars/cumin.yml`, which is encrypted with Ansible Vault. Its current vault password is `cumin-old-41`.

1. Create the file `vault-new.txt` in the project folder. It contains the password `cumin-new-88` and has the mode `0600`.
2. Change the vault password of `vars/cumin.yml` to the one in `vault-new.txt`. The file stays encrypted.
3. In `vars/cumin.yml`, change the value of `cumin_token` to `second-harvest`. Leave `cumin_owner` as it is.
4. Run `cumin.yml`, unchanged, with `vault-new.txt` as the vault password file.

## Hints

### Hint 1

`ansible-vault --help` lists the actions: `create`, `view`, `edit`, `encrypt`, `decrypt`, `rekey`. Each has its own help, for example `ansible-vault rekey --help`.

### Hint 2

`rekey` needs two passwords: the current one (it asks, or takes `--vault-password-file`) and the new one (`--new-vault-password-file`). Do not decrypt the file and encrypt it again: between the two commands the secret lies on disk in clear text.

### Hint 3

`ansible-vault edit --vault-password-file vault-new.txt vars/cumin.yml` decrypts into a temporary file, opens the editor, and encrypts again when you quit. `ansible-vault view` with the same option shows the result.

## Checks

- vault-new.txt holds the new vault password and has mode 0600
- vars/cumin.yml is still encrypted with Ansible Vault
- vars/cumin.yml opens with vault-new.txt and holds cumin_token second-harvest and cumin_owner kitchen
- The old vault password no longer opens vars/cumin.yml
- The new token appears in no file of the project folder in clear text
- cumin.yml passes the syntax check with vault-new.txt
- /etc/cumin-token.conf on both nodes holds token=second-harvest and owner=kitchen

## Solution

```bash
cd ~/rhce/cont-vault-02
echo 'cumin-new-88' > vault-new.txt
chmod 0600 vault-new.txt
ansible-vault rekey --new-vault-password-file vault-new.txt vars/cumin.yml
```

`rekey` asks for the current password: type `cumin-old-41`. Then change the value:

```bash
ansible-vault edit --vault-password-file vault-new.txt vars/cumin.yml
```

In the editor the file must end up like this:

```yaml
---
cumin_token: second-harvest
cumin_owner: kitchen
```

```bash
ansible-vault view --vault-password-file vault-new.txt vars/cumin.yml
head -n 1 vars/cumin.yml
ansible-playbook --syntax-check --vault-password-file vault-new.txt cumin.yml
ansible-playbook --vault-password-file vault-new.txt cumin.yml
```

Why it works: a vault file is encrypted with a key derived from the vault password. `rekey` decrypts it in memory with the old password and writes it back encrypted with the new one, so the content never touches the disk in clear text and the old password stops working. `edit` does the same round trip around your editor (`$EDITOR`, `vi` by default). The playbook did not change: it loads `vars/cumin.yml` through `vars_files`, and only the option that supplies the password differs. To avoid the option on every command, put `vault_password_file = ./vault-new.txt` under `[defaults]` in `ansible.cfg`.

Not verified on a real machine: that `ansible-vault rekey` prompts for the current password when only `--new-vault-password-file` is given (if it does not, write the old password into a temporary file, pass it with `--vault-password-file`, and delete the file afterwards).
