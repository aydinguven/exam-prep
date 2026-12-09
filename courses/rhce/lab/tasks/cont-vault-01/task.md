---
id: cont-vault-01
title: Keep a user's password in an encrypted variable file
domain: content
competency: cont-vault
host: cp1
minutes: 15
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Protecting sensitive data with Ansible Vault
    url: https://docs.ansible.com/ansible/latest/vault_guide/index.html
  - label: ansible.builtin.user module
    url: https://docs.ansible.com/ansible/latest/collections/ansible/builtin/user_module.html
---

## Task

Work on `cp1` in `/home/student/rhce/cont-vault-01`. The folder holds an `ansible.cfg` and an `inventory` with the group `vaulted` (both managed nodes).

1. Create the file `vault-pass.txt` in the project folder. It contains the vault password `forge-key-17` and has the mode `0600`.
2. Create the variable file `secrets.yml`, encrypted with Ansible Vault using that password. It defines one variable: `lithium_password` with the value `Smelt-4-Lab`.
3. Write a playbook `users.yml` that loads `secrets.yml` and creates the user `lithium` on every managed node with that password, stored as a SHA-512 hash. A second run must not change the password again.
4. Run the playbook without typing the vault password by hand.

The clear-text password must not appear in any file of the project folder.

## Hints

### Hint 1

`ansible-vault create <file>` opens an editor and encrypts what you save; `ansible-vault encrypt <file>` encrypts a file that exists; `ansible-vault view <file>` shows it. All of them, and `ansible-playbook`, take `--vault-password-file <file>` instead of asking.

### Hint 2

The `password` parameter of `ansible.builtin.user` expects a hash, not the password itself. The filter `password_hash('sha512')` turns the one into the other: `"{{ lithium_password | password_hash('sha512') }}"`.

### Hint 3

The filter picks a new random salt on every run, so the hash differs each time and the task would always report "changed". `update_password: on_create` sets the password only when the user is created.

## Checks

- vault-pass.txt exists with mode 0600
- The first line of secrets.yml shows that the file is encrypted with Ansible Vault
- secrets.yml opens with the password in vault-pass.txt and defines lithium_password
- users.yml passes the syntax check with the vault password file
- The clear-text password appears in no file of the project folder
- The user lithium exists on both nodes
- lithium has a SHA-512 password hash on both nodes and the account is not locked

## Solution

```bash
cd ~/rhce/cont-vault-01
echo 'forge-key-17' > vault-pass.txt
chmod 0600 vault-pass.txt
ansible-vault create --vault-password-file vault-pass.txt secrets.yml
```

In the editor, type this one line, then save and quit:

```yaml
lithium_password: Smelt-4-Lab
```

`head -n 1 secrets.yml` now prints `$ANSIBLE_VAULT;1.1;AES256`.

`users.yml`:

```yaml
---
- name: User with a vaulted password
  hosts: all
  vars_files:
    - secrets.yml
  tasks:
    - name: Create the user
      ansible.builtin.user:
        name: lithium
        password: "{{ lithium_password | password_hash('sha512') }}"
        update_password: on_create
        state: present
```

```bash
ansible-playbook --syntax-check --vault-password-file vault-pass.txt users.yml
ansible-playbook --vault-password-file vault-pass.txt users.yml
ansible-vault view --vault-password-file vault-pass.txt secrets.yml
```

Why it works: Vault encrypts the whole file with AES-256 and a key derived from the vault password; the first line marks it so Ansible knows to decrypt it when `vars_files` loads it. Without a vault password, `ansible-playbook` stops with "Attempting to decrypt but no vault secrets found"; `--vault-password-file` (or `vault_password_file = ./vault-pass.txt` under `[defaults]` in `ansible.cfg`) supplies it without a prompt. `/etc/shadow` stores hashes, so the plain value goes through `password_hash('sha512')` first, which gives a string that starts with `$6$`. `update_password: on_create` keeps later runs from replacing it with a freshly salted hash.

Not verified on a real machine: `password_hash('sha512')` runs on the control node and, without the Python package `passlib`, uses Python's `crypt` module. That module exists in Python 3.12 (the system Python of the RHEL 10 family) but is deprecated, so a deprecation warning is possible. If the filter fails, create the hash once with `openssl passwd -6` and store the hash in the vault file instead.
