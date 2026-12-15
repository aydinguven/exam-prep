---
id: base-yaml
title: YAML and vim speed
domain: foundations
competency: base-yaml
order: 3
minutes: 22
---

## The idea

Every Kubernetes object is a tree of settings, and YAML is that tree written as text. YAML has no brackets: **indentation is the structure**. One space too many and a field hangs under the wrong parent, or the file does not parse at all.

In the exam you rarely write a manifest from an empty file. You generate it, or copy an example from the docs, and change a few lines in vim. Two skills make that quick: seeing the structure at a glance, and moving lines in vim without wrecking the indentation.

## Maps and lists

There are two building blocks. A **map** is a set of `key: value` pairs; keys in the same column belong to the same map. A **list** is a series of items that each start with `- `.

```yaml
apiVersion: v1
kind: Pod
metadata:                      # a map inside the top-level map, 2 spaces in
  name: cache
  labels:
    app: cache
spec:
  containers:                  # a list: plural name, items start with "- "
  - name: cache                # first item, itself a map: name, image, ports, env
    image: redis:7             # same column as "name", so same item
    ports:
    - containerPort: 6379      # a number
    env:
    - name: MAX_CLIENTS
      value: "200"             # a string that looks like a number: quoted
  - name: probe                # second item of containers
    image: busybox:1.36
    command: ["sleep", "3600"] # a list written on one line
```

A value that spans several lines, such as a config file inside a ConfigMap, is written as a **block**. `|` after the key keeps the line breaks, and the text is every following line that is indented further than the key:

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: site
data:
  motd: |                      # two lines, each ending in a line break
    welcome
    to the shop
  path: |-                     # |- drops the line break after the last line
    /srv/site
```

The dash may sit in the same column as the parent key, which is how kubectl prints it, or two spaces further in. Both are valid; do not mix them inside one list.

## The mistakes that break manifests

| Mistake | What kubectl says | Repair |
|---|---|---|
| A key one space off from its siblings | A parser error with a line number, such as "did not find expected key" or "mapping values are not allowed in this context" | Line it up. The number can be one line off |
| A tab | "found character that cannot start any token" | Spaces only |
| A list written as a map (the `- ` is missing) | The API server refuses an "object" in a field whose type starts with `[]` | Put `- ` in front of the first key of each item |
| A number where a string is required | "cannot unmarshal number into ... of type string" | Quote it: `"8080"`, `"true"` |
| A misspelled or misplaced field | "unknown field" with the path of the field | `kubectl explain <type>.<path>` shows the valid names |
| No space after the colon | `image:nginx` is read as one word, not as a key and a value | `image: nginx` |

The first two are YAML errors: the file is not read at all. The others are valid YAML that the API server rejects. Either way, apply, read the message, repair one thing, apply again.

```text
        ports:
          containerPort: 80        wrong: ports is a list, this is a map

        ports:
        - containerPort: 80        right
```

Which values need quotes? YAML reads `300`, `1.5`, `true`, `yes`, `no` and `null` as numbers, booleans or nothing. Fields that want a string need them quoted: the `value` of an env var, label and annotation values, the items of `command` and `args`, ConfigMap data. Fields that want a number must not be quoted: `replicas`, `containerPort`. `kubectl explain` prints the type next to every field: `<string>`, `<integer>`, `<[]Object>` (a list) or `<map[string]string>`.

## Several objects in one file

A line with only `---` starts a new object. `kubectl apply -f` creates them all, in order.

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: cache-settings
data:
  MAX_CLIENTS: "200"
---
apiVersion: v1
kind: Pod
metadata:
  name: cache
spec:
  containers:
  - name: cache
    image: redis:7
```

Forget the `---` and the second `kind` and `metadata` are duplicate keys of the first object: the file is rejected, or worse, half of it is applied.

## A minimal .vimrc

Type this once at the start of the exam:

```bash
cat >> ~/.vimrc <<'EOF'
set expandtab
set tabstop=2
set shiftwidth=2
set autoindent
EOF
```

`expandtab` turns the Tab key into spaces, `tabstop` and `shiftwidth` make one indent step two columns, and `autoindent` starts a new line in the column of the line above.

## The vim moves that matter

Vim starts in normal mode, where keys are commands. `i` starts typing, `Esc` returns to normal mode.

| Keys | Effect |
|---|---|
| `i`, `A`, `o` | Insert at the cursor, append at the end of the line, open a line below |
| `:wq`, `:q!` | Save and quit, quit without saving |
| `dd`, `3dd` | Cut the line, or 3 lines |
| `yy`, `3yy`, `p`, `P` | Copy the line or 3 lines, paste below, paste above |
| `V`, move with `j` or `k`, then `>` or `<` | Select whole lines, indent or unindent them one step |
| `.` | Repeat the last change, for example one more indent step |
| `u`, `Ctrl-r` | Undo, redo |
| `/text`, `n`, `N` | Search, next match, previous match |
| `gg`, `G`, `:17` | First line, last line, line 17 |
| `x`, `cw`, `D` | Delete a character, change a word, delete to the end of the line |
| `:set number` | Show line numbers, to find the line an error names |
| `:set paste`, `:set nopaste` | Switch auto-indent off before you paste from the docs, and on again |

The move that saves most time: put the cursor on the first line of a block, press `V`, go down to its last line, press `>` and then `.` until the block sits where it belongs. Pasting without `:set paste` makes every line walk further to the right.

## Generate instead of typing

```bash
kubectl run cache --image=redis:7 --port=6379 --dry-run=client -o yaml > cache.yaml
kubectl create deployment web --image=nginx:1.27 --dry-run=client -o yaml > web.yaml
kubectl apply -f cache.yaml --dry-run=server     # let the API server check it; nothing is created
```

A generated file has correct indentation and field names, so you only add to it. For what no command generates (volumes, probes, a NetworkPolicy), copy the nearest example from kubernetes.io and adapt it.

## Exam traps

- Adding a second `spec:`, `containers:` or `env:` key when one already exists. Extend the existing one.
- Pasting a block from the docs at the wrong depth. Repair it with `V` and `>`; do not retype it.
- Quoting everything to be safe. `replicas: "3"` is rejected just like `value: 300`.
- Editing for minutes without testing. `kubectl apply --dry-run=server -f <file>` costs two seconds.

## Find it in the docs

- [Objects in Kubernetes](https://kubernetes.io/docs/concepts/overview/working-with-objects/)
- [Kubernetes API reference](https://kubernetes.io/docs/reference/kubernetes-api/)
- [kubectl quick reference](https://kubernetes.io/docs/reference/kubectl/quick-reference/)

## Try it

```bash
kubectl create namespace try-yaml
kubectl -n try-yaml run cache --image=redis:7 --port=6379 --dry-run=client -o yaml > cache.yaml
vim cache.yaml
```

In vim: copy the two lines of the `ports` block with `2yy`, paste them with `p`, and turn the copy into an `env` list with one variable `MAX_CLIENTS` whose value is `"200"`. Indent and unindent the new block with `V`, `>` and `<`, undo with `u`, until it feels routine. Save, then:

```bash
kubectl -n try-yaml apply -f cache.yaml --dry-run=server
kubectl -n try-yaml apply -f cache.yaml
kubectl -n try-yaml exec cache -- printenv MAX_CLIENTS
```

Now remove the quotes around `200` in the file and run the dry run again to see the message. Clean up:

```bash
kubectl delete namespace try-yaml
rm cache.yaml
```

Then do the task for this topic.
