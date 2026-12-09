---
id: run-proc
title: Processes, scheduling priority and tuning profiles
domain: operate
competency: run-proc
order: 2
minutes: 20
---

## The idea

A **process** is a running program. Each has a number (the PID), an owner, a parent process and a share of CPU and memory. Three jobs come up at the exam: find the process that eats the machine, stop it or slow it down, and set the system's tuning profile.

The kernel's scheduler decides which process gets the CPU next. You influence it with the **nice value**: a number from -20 to 19. The higher the number, the "nicer" the process is to the others, so the less CPU it gets when there is competition. A new process starts with 0.

**TuneD** is a separate thing: a service that applies a named set of kernel and device settings (a **profile**) to the whole machine.

## Find the heavy processes

```bash
top                                            # live view, sorted by CPU
ps aux --sort=-%cpu | head -n 5                # top CPU users, once
ps aux --sort=-%mem | head -n 5                # top memory users
ps -eo pid,ppid,user,ni,pcpu,pmem,comm --sort=-pcpu | head
pgrep -l chrony                                # PIDs by name
uptime                                         # load average: 1, 5, 15 minutes
free -h                                        # memory in use and available
```

Inside `top`:

| Key | Effect |
|---|---|
| `P`, `M` | sort by CPU, by memory |
| `k` | kill: asks for PID and signal |
| `r` | renice: asks for PID and value |
| `u` | show one user only |
| `1` | one line per CPU |
| `q` | quit |

`ps aux` shows `%CPU` averaged over the life of the process, `top` shows the last few seconds. A load average above the number of CPUs (`nproc`) means processes are waiting.

## Stop a process

Stopping means sending a **signal**.

| Signal | Number | Meaning |
|---|---|---|
| `TERM` | 15 | Please exit. The default. The process can clean up. |
| `KILL` | 9 | Removed by the kernel at once. Cannot be caught or ignored. |
| `HUP` | 1 | Hang up. Many services reread their configuration. |
| `STOP`, `CONT` | 19, 18 | Pause and resume. |

```bash
kill 1234                  # TERM to one PID
kill -9 1234               # KILL when TERM did not help
kill -l                    # list all signals
pkill betelgeuse           # TERM to every process with that name
pkill -u ada               # every process of a user
pkill -9 -x sleep          # -x: exact name, not part of a name
```

Try `TERM` first and check with `pgrep`. You can signal your own processes, `root` can signal any. A service belongs to systemd: stop it with `systemctl stop`, or systemd may start it again.

## Adjust the priority

```bash
nice -n 10 tar -czf /tmp/backup.tar.gz /etc &   # start a command with nice 10
ps -o pid,ni,comm -p 1234                       # show the nice value (column NI)
renice -n 5 -p 1234                             # change a running process
sudo renice -n -5 -p 1234                       # negative values need root
sudo renice -n 10 -u ada                        # every process of a user
sudo renice -n 10 -p "$(pgrep -x capella)"      # by name
```

`nice` starts something new. `renice` changes something that runs and keeps its PID. An ordinary user can only raise the value of their own processes, never lower it again.

Real-time scheduling policies are set with `chrt` and are unlikely at this exam: read `man chrt` once.

## Tuning profiles

```bash
sudo systemctl enable --now tuned        # running now and after every boot
tuned-adm active                         # the current profile
tuned-adm list                           # all profiles with a description
tuned-adm recommend                      # what TuneD suggests for this machine
sudo tuned-adm profile throughput-performance
sudo tuned-adm verify                    # do the settings match the profile
sudo tuned-adm off                       # no profile
```

| Profile | For |
|---|---|
| `balanced` | general use |
| `powersave` | lowest power draw |
| `throughput-performance` | servers, maximum throughput |
| `latency-performance` | low latency at the cost of power |
| `virtual-guest`, `virtual-host` | a VM, a hypervisor |

The list on your machine is what counts: take names from `tuned-adm list`, not from memory. `tuned-adm profile` applies the profile at once and stores its name in `/etc/tuned/active_profile`. The `tuned` service applies it again at boot, so the service must be enabled.

## Exam traps

- "Lower the priority" means a **higher** nice value. "Nice value 10" means `renice -n 10`, not `-10`.
- `renice` on a process that the task says must keep running: do not kill and restart it, the PID is checked.
- `pkill na` kills everything with `na` in its name. Use `-x` or look first with `pgrep -l`.
- `kill -9` leaves no time to clean up. Use it only when `TERM` fails.
- A killed process that comes back is a service or has a parent that restarts it. Find the parent with `ps -o ppid= -p PID`.
- `tuned-adm profile` with `tuned` disabled works until the next reboot only.
- After `tuned-adm profile`, read `tuned-adm active` to confirm.

## Find it on the system

- `man ps`: the section STANDARD FORMAT SPECIFIERS lists the column names for `-o`, and EXAMPLES is at the end.
- `man top`, or `h` inside `top`.
- `man kill`, `man 7 signal` for the signal table, `man pkill`.
- `man nice`, `man renice`.
- `man tuned-adm`, `man tuned-profiles`. The profiles themselves are directories below `/usr/lib/tuned/` (check the exact path with `rpm -ql tuned | grep tuned.conf | head`).

## Try it

On `cp1`, as `student`:

```bash
sleep 600 &
nice -n 5 sleep 601 &
ps -o pid,ni,pcpu,comm -u student
renice -n 10 -p "$(pgrep -n -u student -x sleep)"
ps -o pid,ni,comm -u student
renice -n 0 -p "$(pgrep -n -u student -x sleep)"     # refused: you cannot lower it
pkill -u student -x sleep
pgrep -u student -l sleep || echo "none left"

ps aux --sort=-%mem | head -n 4
systemctl is-enabled tuned; systemctl is-active tuned
tuned-adm active
tuned-adm list
tuned-adm recommend
```

Do not change the profile here: the task does that. Then do the task for this topic.
