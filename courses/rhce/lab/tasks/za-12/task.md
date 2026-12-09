---
id: za-12
title: Vault-encrypted variable file with a password file
domain: content
competency: cont-vault
host: cp1
minutes: 10
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Ansible Vault
    url: https://docs.ansible.com/ansible/latest/vault_guide/index.html
  - label: ansible-vault command line
    url: https://docs.ansible.com/ansible/latest/cli/ansible-vault.html
---

## Task

Work on `cp1` in the project directory `/home/student/rhce/exam-a`, with the `ansible.cfg` and the inventory from za-01.

1. Create the file `avocet-vault-pass` in the project directory with mode `0600`. It contains the vault password `Nest-Key-2026`.
2. Create the file `avocet-vault.yml` in the project directory, encrypted with Ansible Vault using the password in `avocet-vault-pass`. It defines two variables:
   - `avocet_dev_password` with the value `Nest-4-Devs`,
   - `avocet_mgr_password` with the value `Roost-7-Mgrs`.
3. Neither of the two values may appear in clear text in any file of the project directory.

A later task uses this file to set account passwords.

## Hints

### Hint 1

`ansible-vault --help` lists the actions: `create`, `encrypt`, `view`, `edit`, `rekey`, `decrypt`. Each takes `--vault-password-file <file>` so that it does not ask for the password.

### Hint 2

`ansible-vault create --vault-password-file avocet-vault-pass avocet-vault.yml` opens an editor on a new file and encrypts it when you save. Inside, write plain YAML: `name: value`.

### Hint 3

Without an editor: write the two lines in clear text, then `ansible-vault encrypt --vault-password-file avocet-vault-pass avocet-vault.yml`. `ansible-vault view` with the same option shows the content again; `head -n 1` of the file must start with `$ANSIBLE_VAULT`.

## Checks

- avocet-vault-pass exists with mode 0600
- The first line of avocet-vault.yml shows that the file is encrypted with Ansible Vault
- avocet-vault.yml opens with the password in avocet-vault-pass
- avocet_dev_password has the value Nest-4-Devs
- avocet_mgr_password has the value Roost-7-Mgrs
- The vault file exists and neither password appears in clear text in the project directory

## Solution

```bash
cd ~/rhce/exam-a
echo 'Nest-Key-2026' > avocet-vault-pass
chmod 0600 avocet-vault-pass
printf 'avocet_dev_password: Nest-4-Devs\navocet_mgr_password: Roost-7-Mgrs\n' > avocet-vault.yml
ansible-vault encrypt --vault-password-file avocet-vault-pass avocet-vault.yml
ansible-vault view --vault-password-file avocet-vault-pass avocet-vault.yml
head -n 1 avocet-vault.yml
```

The content of `avocet-vault.yml` before it is encrypted:

```yaml
avocet_dev_password: Nest-4-Devs
avocet_mgr_password: Roost-7-Mgrs
```

Why it works: Ansible Vault encrypts a whole file with a key derived from the vault password; what is left on disk starts with the header `$ANSIBLE_VAULT;1.1;AES256` and is safe to keep next to the playbooks. `--vault-password-file` gives the password to `ansible-vault` now and to `ansible-playbook` later, which decrypts in memory while loading the file with `vars_files`. Mode `0600` keeps the password file readable by you alone. The line `vault_password_file = ./avocet-vault-pass` under `[defaults]` in `ansible.cfg` would save typing the option on every run; the checks of this exam pass the option themselves, so both ways work. If you typed the values on the command line, as above, they are in the history of your shell but not in the project directory.

Not verified on a real machine: that commands which pass `--vault-password-file` still work when `ansible.cfg` also sets `vault_password_file` to the same file (the same password is then supplied twice, which Ansible is expected to accept).
