---
id: cont-vault
title: Ansible Vault
domain: content
competency: cont-vault
order: 2
minutes: 20
---

## The idea

Playbooks need secrets: a user's password, a database password, an API key. Written in clear text into a variable file, they are readable by anyone who can read the project or its Git history. **Ansible Vault** encrypts a file with a password (AES-256). The encrypted file stays in the project and can be committed. Whoever runs the playbook supplies the vault password, and Ansible decrypts the content in memory only.

Vault protects files **at rest on the control node**. It does not hide a value while a task runs: `-v` output and `debug` print it unless you add `no_log: true` to the task.

You can encrypt any file, but the usual object is a variable file that a play loads with `vars_files`, or a file under `group_vars/`.

## Create, view and change encrypted files

```bash
ansible-vault create secrets.yml           # asks for a new password, opens an editor
ansible-vault view secrets.yml             # shows the content
ansible-vault edit secrets.yml             # decrypts into the editor, encrypts on save
ansible-vault encrypt vars/plain.yml       # encrypts an existing file in place
ansible-vault decrypt vars/plain.yml       # back to clear text, in place
ansible-vault rekey secrets.yml            # changes the password
```

Inside the editor you write ordinary YAML:

```yaml
---
db_password: Example-Secret-1
api_token: 0123456789abcdef
```

After saving, the file on disk looks like this, and `head -n 1` is the quick test for "is it encrypted":

```text
$ANSIBLE_VAULT;1.1;AES256
62313365396662343061393464336163383764373764613633653634306231386433626436623361
6134333665353966363534333632666535333761666131620a663537646436643839616531643561
```

The editor is the one in the environment variable `EDITOR`, `vi` if it is unset. `export EDITOR=vim` or `EDITOR=nano ansible-vault edit secrets.yml` changes it.

## Supply the vault password

Typing the password at every command is slow and does not work in scripts. There are three ways to supply it:

```bash
ansible-playbook site.yml --ask-vault-pass                       # prompt
ansible-playbook site.yml --vault-password-file vault-pass.txt   # read from a file
ansible-vault view --vault-password-file vault-pass.txt secrets.yml
```

or permanently in `ansible.cfg`:

```ini
[defaults]
vault_password_file = ./vault-pass.txt
```

The password file contains the password on one line. Protect it and keep it out of Git:

```bash
echo 'forge-key-17' > vault-pass.txt
chmod 0600 vault-pass.txt
echo 'vault-pass.txt' >> .gitignore
```

The same options work for every `ansible-vault` subcommand, for `ansible-playbook`, for `ansible` and for `ansible-navigator run`. With the navigator, prefer the password file: it does not handle password prompts reliably, and with an execution environment the file must be inside the project folder to be visible in the container.

## Use vaulted variables in a playbook

```yaml
---
- name: User with a vaulted password
  hosts: all
  vars_files:
    - secrets.yml
  tasks:
    - name: Create the user
      ansible.builtin.user:
        name: dbops
        password: "{{ db_password | password_hash('sha512') }}"
        update_password: on_create
        state: present
      no_log: true
```

```bash
ansible-playbook --vault-password-file vault-pass.txt site.yml
```

Nothing in the playbook says that `secrets.yml` is encrypted. Ansible sees the header line and decrypts with the password it was given. Without a password the run stops with "Attempting to decrypt but no vault secrets found". `no_log: true` keeps the task's parameters and result out of the output and the log.

A good habit for larger projects: keep two files per group, `group_vars/db/vars.yml` in clear text and `group_vars/db/vault.yml` encrypted. The clear file contains `db_password: "{{ vault_db_password }}"`, the vault file defines `vault_db_password`. You can then search for a variable with `grep` and still see where it is used.

## Encrypt a single value

Instead of a whole file, one value can be encrypted and pasted into a clear-text file:

```bash
ansible-vault encrypt_string --vault-password-file vault-pass.txt 'Example-Secret-1' --name 'db_password'
```

The command prints a block to copy into a variable file:

```text
db_password: !vault |
          $ANSIBLE_VAULT;1.1;AES256
          39336433613231346231376132636263653265303135643738383263326335383938343335396535
          3564356166653331373031393765316233343830376134360a313430383062366133343662346439
```

`ansible-vault view` cannot show such a value. Print it with an ad hoc command instead: `ansible localhost -m ansible.builtin.debug -a "var=db_password" -e @vars.yml --vault-password-file vault-pass.txt`.

## More than one password

A **vault ID** is a label for a password, for projects that encrypt development and production secrets differently:

```bash
ansible-vault create --vault-id dev@dev-pass.txt dev-secrets.yml
ansible-vault create --vault-id prod@prompt prod-secrets.yml
ansible-playbook site.yml --vault-id dev@dev-pass.txt --vault-id prod@prompt
```

The form is `label@source`, where the source is a file or the word `prompt`. Ansible tries every password it was given on every encrypted file, so the label mostly helps you see which is which. Details: `ansible-vault --help` and `ansible-vault create --help`.

## Exam traps

- A playbook that loads a vault file fails without a vault password, including for `--syntax-check`. Add the password option to every command.
- `--ask-vault-pass` and `--vault-password-file` together are redundant; pick one. If the task says "the password is stored in file X", use the file.
- `ansible-vault encrypt` on a file that is already encrypted is an error; `ansible-vault decrypt` leaves the secret in clear text on disk. To change content use `edit`, to change the password use `rekey`.
- The password file must contain exactly the password. `echo` adds a final newline, which is fine; a trailing space is part of the password.
- An executable password file is run as a script and its output is used as the password. Mode `0600`, not `0700`.
- `password:` of `ansible.builtin.user` needs a hash. The vaulted clear text goes through `password_hash('sha512')`.
- A secret typed into `-e db_password=...` ends up in the shell history. Keep secrets in the vault file.
- If you forget the vault password, the content is gone. There is no recovery.

## Find it on the system

- `ansible-vault --help` and `ansible-vault <subcommand> --help` (`create`, `edit`, `view`, `encrypt`, `decrypt`, `rekey`, `encrypt_string`)
- `ansible-playbook --help | grep -i vault`
- `ansible-config list | grep -i -A8 vault_password_file`
- `ansible-doc -t keyword no_log`, if your version supports the `keyword` type
- `ansible-doc -t filter ansible.builtin.password_hash`

## Try it

On `cp1`, as `student`. Everything stays in one folder on `cp1`; no managed node is contacted.

```bash
mkdir ~/try-vault && cd ~/try-vault
echo 'try-vault-pass' > vault-pass.txt && chmod 0600 vault-pass.txt
printf -- '---\ntry_secret: only-a-test\n' > secrets.yml
ansible-vault encrypt --vault-password-file vault-pass.txt secrets.yml
head -n 1 secrets.yml
ansible-vault view --vault-password-file vault-pass.txt secrets.yml
ansible localhost -m ansible.builtin.debug -a "var=try_secret" -e @secrets.yml --vault-password-file vault-pass.txt
ansible localhost -m ansible.builtin.debug -a "var=try_secret" -e @secrets.yml
ansible-vault encrypt_string --vault-password-file vault-pass.txt 'another-test' --name 'try_inline'
echo 'new-try-pass' > new-pass.txt && chmod 0600 new-pass.txt
ansible-vault rekey --vault-password-file vault-pass.txt --new-vault-password-file new-pass.txt secrets.yml
ansible-vault view --vault-password-file new-pass.txt secrets.yml
cd ~ && rm -rf ~/try-vault
```

The second `debug` command fails on purpose: it shows the error you get without a vault password. Then do the task for this topic.
