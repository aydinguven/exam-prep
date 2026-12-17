# Install guide

From nothing to your first practice task, step by step. Plan about 15 minutes for the app and 20 to 40 minutes for the lab, most of it waiting.

You can stop after step 4 and still use the lessons, speed cards and study plan. The practice tasks and mock exams need the lab (steps 5 to 8).

The AWS courses (SAA Trainer and AIF Trainer) and Spring Trainer have no lab machines: their exams are made of questions, and their practice questions and mock exams run in the app. For those courses you are done after step 4, and you need neither ssh nor a place for VMs. Spring Trainer has no lab of any kind. The optional lab tasks of the AWS courses run in your own AWS account instead: they need the [AWS CLI version 2](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html) on this PC (2.32.0 or newer) and an AWS account you may use for practice, which you sign in to from the app, **and the resources they build cost money while they exist**. Open **Guides > AWS lab setup** in the app for the cost warning, the sign-in, a budget alert and the complete cleanup. Like the lab machines, they need the app's local server: run it as described here, or use the Windows package (see the README).

## What you need

| | Needed for | Details |
|---|---|---|
| A PC with Windows, macOS or Linux | the app | The app runs on your own PC and is opened in a browser. Nothing is hosted anywhere. |
| Node.js 22 or newer | the app | Node.js 20.19 or newer also works. |
| An ssh client and an ssh key | the lab | The app reaches the lab machines over ssh. Windows 10 and 11, macOS and Linux all ship an ssh client. |
| A place to run three virtual machines | the lab | See the next table. |

The lab is three virtual machines (VMs) with 2 vCPU and 4 GB of memory each, so 12 GB of memory in total, and about 90 GB of disk (150 GB for the Red Hat courses, which add two small disks per VM). They can live in one of these places:

| Where | What the app does | Tried on a real host |
|---|---|---|
| A Proxmox VE host | creates, starts, stops and snapshots the VMs | yes (Kubernetes courses) |
| Hyper-V on this PC (Windows Pro or Server) | the same | no |
| VMware vCenter or ESXi | the same, for the Kubernetes courses only | no |
| Three machines you made yourself, anywhere | names them and connects to them; you manage power and snapshots | no |

"Tried: no" means the code was written from the vendor's documentation and checked by tests, but never run against the real thing. The **Check** step in the app changes nothing and is the place to start.

The two Red Hat courses (RHCSA, RHCE) have not been run on real machines at all yet. The two Kubernetes courses (CKA, CKAD) have.

## Step 1: install Node.js and Git

Pick your system. If `node --version` already prints 22 or higher, skip this step.

**Windows** (in PowerShell):

```powershell
winget install OpenJS.NodeJS.LTS
```

```powershell
winget install Git.Git
```

Close the window and open a new one afterwards, so the new commands are found.

**macOS** (with [Homebrew](https://brew.sh)):

```bash
brew install node git
```

**Linux**: install Node.js 22 from [nodejs.org](https://nodejs.org/en/download) or your distribution, and `git` from your package manager. The Node.js that older distributions ship is too old.

Git is only used to download the project and to fetch updates. Without it, download the ZIP in step 2 instead.

## Step 2: get the project

```powershell
git clone https://github.com/aydinguven/exam-prep.git
```

```powershell
cd exam-prep
```

Without Git: open https://github.com/aydinguven/exam-prep, choose **Code > Download ZIP**, unpack it, and open a terminal in the unpacked folder.

## Step 3: install the packages and check this PC

```powershell
npm install
```

```powershell
npm run check-setup
```

The check lists what this PC has and what is missing, with the fix for each line. It changes nothing. Lines marked `FAIL` need fixing; lines marked `note` only matter for the lab platform they name.

If it reports that you have no ssh key, create one. Press Enter at every question for a key without a passphrase:

```powershell
ssh-keygen -t ed25519
```

A key that is protected by a passphrase only works if an ssh agent holds it unlocked, because the app cannot type the passphrase for you. The simplest way around that is a second key just for the lab, without a passphrase, named after the course: `cka_lab`, `ckad_lab`, `rhcsa_lab` or `rhce_lab`. The app prefers such a key when it exists. Press Enter twice when it asks for a passphrase:

```powershell
ssh-keygen -t ed25519 -f "$HOME/.ssh/cka_lab"
```

## Step 4: start the app

```powershell
npm start
```

Open http://localhost:5173 and choose a course. Leave the terminal window open while you use the app; closing it stops the app. Start it again with the same command.

The app is only reachable from your own PC. Your progress is kept in the browser you use, per course; **Settings > Export to file** saves a copy.

You can now read lessons, drill speed cards and set an exam date for a study plan. The rest of this guide sets up the lab.

## Step 5: prepare the place for the VMs

Do the part for the place you chose.

**Proxmox VE**

1. Make sure this PC can log in to the Proxmox host as `root` over ssh. Either copy your key there (`ssh-copy-id root@HOST` on macOS and Linux; on Windows, add the content of your `.pub` file to `/root/.ssh/authorized_keys` on the host), or type the root password into the app later.
2. Pick three free addresses in your network that your router's DHCP does not hand out.

**Hyper-V on this PC**

1. Turn on Hyper-V: **Turn Windows features on or off > Hyper-V**, then restart.
2. Install QEMU for Windows from https://www.qemu.org/download/#windows. The app uses its `qemu-img.exe` to convert the VM image.
3. Create an **external** virtual switch in Hyper-V Manager, so the VMs get addresses in your network.
4. Stop the app and start it again from a PowerShell window opened with **Run as administrator**. Creating VMs needs that.

**VMware vCenter** (Kubernetes courses only)

1. Download `govc` from https://github.com/vmware/govmomi/releases and put it in a folder that is on your `PATH`.
2. Restart the app so it finds the tool.

**VMware ESXi** (Kubernetes courses only)

1. Turn on ssh on the ESXi host (**Host > Actions > Services > Enable Secure Shell**).

**My own machines**

Create three machines yourself, each with:

- the system the course uses (Ubuntu 24.04 for CKA and CKAD; RHEL 10, Rocky Linux 10 or AlmaLinux 10 for RHCSA and RHCE),
- 2 vCPU, 4 GB of memory and a fixed address,
- a user who can use `sudo` without a password,
- your ssh key in that user's `~/.ssh/authorized_keys`,
- for the Red Hat courses, two empty disks of about 10 GB besides the system disk.

## Step 6: create the lab in the app

1. In the app, open **Lab setup** in the sidebar.
2. Under **Where the lab VMs live**, choose your place. For the Red Hat courses, also choose the **System**.
3. Fill in the fields: the host, your network's gateway and DNS server, and the three addresses. The defaults for everything else fit most setups.
4. Run the steps in order (**My own machines** has no Verify step):

| Step | What it does |
|---|---|
| **Check** | Looks at the host and reports what would go wrong. Changes nothing. Fix what it reports and run it again. |
| **Create** | Downloads the system image and creates the three VMs. Takes 10 to 20 minutes. |
| **Verify** | Confirms the VMs answer and can reach each other. |
| **Connect and sync** | Points the app at the first VM, `cp1`, and copies the lab scripts onto it. |

If a step fails, its log is shown right under it. Running a step again is safe: it finishes what is missing.

Choosing Red Hat Enterprise Linux needs two extra things from you: the image file from your Red Hat account, and registering each VM afterwards. The Lab setup page of those courses explains both.

## Step 7: finish the lab

The sidebar shows one more page after **Lab setup**. Follow it once:

| Course | Page | What it does |
|---|---|---|
| CKA | Build the cluster | You install Kubernetes on the three VMs yourself; that is part of the exam. |
| CKAD | Cluster and add-ons | Gets the cluster and its add-ons ready. |
| RHCSA | Lab tools | Installs the tools the tasks use on all three VMs. |
| RHCE | Control node | Installs Ansible on `cp1` and prepares the other two VMs. |

Then, on `cp1`, run the health check of your course. It names anything that is still missing:

```bash
sudo cka doctor
```

Use `ckad`, `rhcsa` or `rhce` instead of `cka` for the other courses. The **Terminal** button in the sidebar opens a terminal on `cp1` inside the app.

Take a snapshot now, in the **Snapshots** box on the Lab setup page. It is your way back when a task leaves a machine in a bad state.

## Step 8: your first task

1. Open **Tasks** and pick one.
2. Under **1. Set up**, press **Run setup on cp1**. The lab is prepared, sometimes by breaking something on purpose. Then press **Start timer**.
3. Solve the task on the lab. **Open terminal on cp1** gives you a terminal inside the app.
4. Under **2. Check**, press **Run check on cp1**. Each requirement is marked passed or failed, and the result is saved to your progress.
5. Under **3. Clean up**, press **Run reset on cp1**.

Every step also shows the command it runs, so you can type it on `cp1` yourself instead and paste the result line into the app.

The study plan (**Study plan** in the sidebar, after you set an exam date under **Settings**) tells you what to do each day.

## Updating

```powershell
git pull
```

```powershell
npm install
```

Start the app, then open **Settings** and press **Sync lab to cp1**, so the scripts on the lab match the new version. The app tells you when the copy on `cp1` is out of date.

## When something goes wrong

| What you see | What to do |
|---|---|
| `npm` or `node` is not recognised | Open a new terminal after installing Node.js. If it still fails, Node.js is not installed. |
| `npm install` fails with a message about the Node.js version | Install Node.js 22 or newer. `node --version` shows what you have. |
| The app does not open, or says port 5173 is in use | Another copy of the app is still running. Close the other terminal window. The app does not move to another port, because your progress is tied to the address. |
| Lab setup says it cannot reach the host | From a terminal on this PC, try `ssh root@HOST` yourself. If that asks for a password, either copy your key to the host or enter the password in Lab setup. |
| ssh asks for a passphrase, or the app says "Permission denied" | Your key has a passphrase. Create a lab-only key as described in step 3. |
| **Check** reports a problem | Each line says what is wrong and usually how to fix it. Nothing was changed, so fix and run it again. |
| **Create** stops halfway | Run it again. It skips what already exists. |
| The app says the lab on `cp1` is out of date | **Settings > Sync lab to cp1**. |
| A task check fails although you solved it | Tick the details box next to **Run check on cp1** and run it again to see what each check found and expected. In the Red Hat courses, the task may be at fault: they are untested. |
| A lab machine no longer answers | Roll back to your snapshot in **Lab setup > Snapshots**. |
| Your progress is gone | Progress lives in one browser, at the address `localhost:5173`. Use the same browser, or import an export under **Settings**. |

## Removing everything

- **The lab:** **Remove lab VMs** at the bottom of **Lab setup** deletes the VMs the app created, and only those.
- **The app:** delete the project folder. Export your progress first if you want to keep it.
