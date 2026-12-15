---
id: f-yaml
title: YAML and vim speed
domain: foundations
competency: f-yaml
order: 3
minutes: 27
---

## The idea

Every Kubernetes object is a small tree of settings, and YAML is how that tree is written down. YAML has no brackets to show structure: **the indentation is the structure**. One space too many and a field belongs to the wrong parent, or the file does not parse at all.

On the exam you rarely write YAML from nothing. You generate it or copy it from the docs, then change a few lines in vim. So you need two skills: reading YAML structure at a glance, and moving blocks of lines in vim without breaking the indentation.

## The rules that bite

There are only two building blocks.

- A **map** is a set of `key: value` pairs. Keys at the same indentation belong to the same map.
- A **list** is a series of items, each starting with `- `.

Read this complete Pod with those two ideas in mind:

```yaml
apiVersion: v1                # top-level map: four keys at column 0
kind: Pod
metadata:                     # the value of metadata is another map, indented 2 spaces
  name: web
  labels:                     # a map of label keys to values
    app: web
spec:
  containers:                 # a LIST: the field name is plural, items start with "-"
  - name: web                 # first item: a map with the keys name, image, ports, env
    image: nginx:1.27         # same column as "name", so same item
    ports:
    - containerPort: 80       # a number
    env:
    - name: APP_PORT
      value: "8080"           # env values must be strings, so numbers need quotes
  - name: helper              # second item of the containers list
    image: busybox:1.36
    command: ["sleep", "3600"]   # a list written on one line
```

| Rule | What goes wrong |
|---|---|
| Spaces only, never tabs | A tab gives `found character that cannot start any token` |
| Two spaces per level, siblings in the same column | `mapping values are not allowed in this context` usually means a line is indented one space off |
| `- ` starts a new list item; the other keys of that item line up with the first key, not with the dash | A misplaced dash silently creates a second, incomplete item |
| A space after every colon and dash | `image:nginx` is one string, not a key and a value |
| Numbers, `true`/`false`, `yes`/`no` are not strings | Fields that want a string (env `value`, label and annotation values) need quotes: `"8080"`, `"true"` |
| Fields that want a number must not be quoted | `replicas: "3"` is rejected |
| `---` on its own line separates objects in one file | Without it the second object overwrites keys of the first |

The dash may sit in the same column as its parent key (as above, how kubectl prints it) or two spaces further in. Both are valid.

A value of several lines, such as a config file in a ConfigMap, is written as a block. `|` after the key keeps the line breaks, and the text is every following line that is indented further than the key:

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: site
data:
  motd: |                      # two lines
    welcome
    to the shop
```

What the two kinds of error look like:

```text
error: error parsing pod.yaml: error converting YAML to JSON: yaml: line 9: mapping values are not allowed in this context
    -> the file is not valid YAML. Go to that line (or the one above) and fix the indentation.

Error from server (BadRequest): ... strict decoding error: unknown field "spec.containers[0].imagee"
    -> valid YAML, but Kubernetes does not know the field: a typo, or the field sits under the wrong parent.
```

## The four top-level fields

Every object you create has the same four keys at column 0:

| Field | Meaning | How to find the right value |
|---|---|---|
| `apiVersion` | Which API group and version defines this type: `v1` for Pod, Service, ConfigMap, Secret, Namespace; `apps/v1` for Deployment, DaemonSet, StatefulSet; `batch/v1` for Job and CronJob | `kubectl api-resources` or the first lines of `kubectl explain <type>` |
| `kind` | The type, in CamelCase | same |
| `metadata` | `name`, `namespace`, `labels`, `annotations` | you choose |
| `spec` | The **desired state**: what you want | `kubectl explain <type>.spec` |

A few types hold data instead of a `spec` (ConfigMap and Secret use `data`).

When you read an object back with `kubectl get -o yaml` there is a fifth key, `status`. You write `spec`; the cluster writes `status`. Comparing them is the core of troubleshooting: `spec.replicas: 3` with `status.readyReplicas: 1` tells you two Pods are not healthy.

## Vim setup for YAML

Put this in `~/.vimrc` once, at the start of the exam, if it is not there already:

```text
set expandtab
set tabstop=2
set shiftwidth=2
```

`expandtab` makes the Tab key insert spaces. `tabstop=2` makes a tab two columns wide. `shiftwidth=2` makes the indent commands move by two columns.

## The vim moves you need

Vim starts in **normal mode**, where keys are commands. Press `i` to type text, `Esc` to return to normal mode.

| Keys | Effect |
|---|---|
| `i`, `A`, `o` | Insert at cursor, append at end of line, open a new line below |
| `Esc` | Back to normal mode |
| `:wq`, `:q!` | Save and quit, quit without saving |
| `dd`, `5dd` | Cut the current line, or 5 lines |
| `yy`, `p`, `P` | Copy the line, paste below, paste above |
| `u`, `Ctrl-r` | Undo, redo |
| `/text`, then `n` | Search forward, next match |
| `gg`, `G`, `:42` | Go to first line, last line, line 42 |
| `x`, `cw` | Delete a character, change a word |
| `V`, move, then `>` or `<` | Select whole lines and indent or unindent them one level |
| `.` | Repeat the last change (press it after `>` to indent once more) |
| `Ctrl-v`, move down, `I`, type spaces, `Esc` | Visual block: insert the same text in front of several lines |
| `:set paste`, `:set nopaste` | Turn auto-indent off before pasting from the docs, and on again after |
| `:set number` | Show line numbers, to find the line an error names |

To move a pasted block two levels right: cursor on its first line, `V`, down to its last line with `j`, `>`, then `.`.

## Working without tmux

One terminal is enough:

- Keep manifests as files named after the task (`q7.yaml`) so you can fix and re-apply.
- To look at something while editing, suspend vim with `Ctrl-z`, run your commands, and return with `fg`. Or run a single command from inside vim with `:!kubectl get pods`.
- Validate before you apply: `kubectl apply -f q7.yaml --dry-run=server` reports mistakes without changing anything.

## Copying from the docs

Flags cannot build everything (volumes, probes, NetworkPolicy). Search kubernetes.io for the type, copy the nearest example with the code block's copy button, and adapt it.

1. In vim: `:set paste`, then `i`, then paste (`Ctrl-Shift-v` in the exam terminal).
2. `Esc`, `:set nopaste`.
3. Change names, namespace, image and values. Delete what the task does not ask for.
4. If you pasted a fragment into an existing file, fix its indentation with `V` and `>`.

Without `:set paste`, auto-indent adds extra spaces to every line and the block walks off to the right.

## Exam traps

- Adding a second `spec:` or `containers:` key instead of extending the existing one. A duplicated key is rejected or silently wins over the first.
- Forgetting quotes on env values and annotations that look like numbers or booleans.
- Writing `apiVersion: v1` for a Deployment. It is `apps/v1`.

## Find it in the docs

- [Objects in Kubernetes](https://kubernetes.io/docs/concepts/overview/working-with-objects/)
- [Kubernetes API reference](https://kubernetes.io/docs/reference/kubernetes-api/)
- [kubectl quick reference](https://kubernetes.io/docs/reference/kubectl/quick-reference/)

## Try it

```bash
printf 'set expandtab\nset tabstop=2\nset shiftwidth=2\n' >> ~/.vimrc

kubectl run web --image=nginx:1.27 --dry-run=client -o yaml > /tmp/web.yaml
vim /tmp/web.yaml
```

In vim: select the container's lines with `V` and `j`, copy them with `y` and paste with `p` to make a second container. Rename it `helper`, give it the image `busybox:1.36` and add `command: ["sleep", "3600"]`. Indent and unindent the block with `V`, `>` and `<`, then undo with `u` until you are comfortable. Save, then check your work without creating anything:

```bash
kubectl apply -f /tmp/web.yaml --dry-run=server
kubectl get pod -n kube-system -l component=etcd -o yaml | less    # find where spec ends and status begins
```

Then do the YAML task.
