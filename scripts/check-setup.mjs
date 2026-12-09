// `npm run check-setup`: tells a new user whether this PC has what the app needs, before they
// start it. Read-only: it runs a few version commands and looks for an ssh key. Nothing is
// installed or changed, and nothing is sent anywhere.
import { spawnSync } from 'node:child_process';
import { existsSync, readdirSync } from 'node:fs';
import { homedir, platform } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..');
const WIN = platform() === 'win32';
let failed = 0;

const line = (mark, text, hint) => {
  console.log(`  ${mark}  ${text}`);
  if (hint) console.log(`        ${hint}`);
};
const ok = (text) => line('ok  ', text);
const warn = (text, hint) => line('note', text, hint);
const bad = (text, hint) => {
  failed += 1;
  line('FAIL', text, hint);
};

/** First line a command prints, or null when it is not installed. */
function version(cmd, args) {
  const res = spawnSync(cmd, args, { encoding: 'utf8', shell: false, windowsHide: true });
  if (res.error || res.status === null) return null;
  return `${res.stdout ?? ''}${res.stderr ?? ''}`.split(/\r?\n/).find((l) => l.trim())?.trim() ?? '';
}

/** Does `have` (like "22.12.0") meet one of the ranges of vite's engines field? */
function nodeIsNewEnough(have) {
  const [maj, min] = have.split('.').map(Number);
  return (maj === 20 && min >= 19) || (maj === 22 && min >= 12) || maj > 22;
}

console.log('\nNeeded to start the app');
const node = process.versions.node;
if (nodeIsNewEnough(node)) ok(`Node.js ${node}`);
else bad(`Node.js ${node} is too old`, 'Install Node.js 22 (LTS) or newer from https://nodejs.org and open a new terminal.');

if (existsSync(join(ROOT, 'node_modules', 'vite'))) ok('Packages are installed (node_modules)');
else bad('Packages are not installed yet', 'Run: npm install');

console.log('\nNeeded to use a lab');
const ssh = version('ssh', ['-V']);
if (ssh !== null) ok(`ssh: ${ssh}`);
else
  bad(
    'ssh was not found',
    WIN
      ? 'Windows: Settings > System > Optional features > add "OpenSSH Client", then open a new terminal.'
      : 'Install the OpenSSH client with your package manager (the package is usually called openssh-client or openssh).',
  );

const sshDir = join(homedir(), '.ssh');
const keys = existsSync(sshDir) ? readdirSync(sshDir).filter((f) => f.endsWith('.pub')) : [];
if (keys.length) ok(`ssh key found: ${keys.join(', ')}`);
else bad('No ssh key in ~/.ssh', 'Create one (press Enter at every question for a key without a passphrase): ssh-keygen -t ed25519');

console.log('\nNeeded only for some lab platforms');
const govc = version('govc', ['version']);
if (govc !== null) ok(`govc: ${govc}`);
else warn('govc not found', 'Only for VMware vCenter. Get it from https://github.com/vmware/govmomi/releases and put it on PATH.');

if (WIN) {
  const qemu = version('qemu-img', ['--version']);
  if (qemu !== null) ok(`qemu-img: ${qemu}`);
  else warn('qemu-img not found', 'Only for Hyper-V on this PC. Install QEMU for Windows from https://www.qemu.org/download/#windows');
} else {
  warn('Hyper-V is a Windows feature', 'On this system, use Proxmox, VMware or your own machines.');
}

console.log('\nNeeded only to change the project');
const git = version('git', ['--version']);
if (git !== null) ok(git);
else warn('git not found', 'Only needed to fetch updates with git pull. https://git-scm.com');

console.log(
  failed
    ? `\n${failed} thing(s) to fix, marked FAIL above. Lines marked "note" matter only for what they name.\n`
    : '\nThis PC is ready. Start the app with: npm start\n',
);
process.exit(failed ? 1 : 0);
