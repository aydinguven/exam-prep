// Builds the standalone Windows version: a folder (and a ZIP of it) that runs the built app with
// its own node.exe, so nothing needs installing on the PC that runs it.
//
//   npm run package:win          (builds first, then packages)
//
// Output, in release/:
//   Exam Prep/
//     launch.bat          double-click to start
//     launch-admin.bat    the same with administrator rights, for Hyper-V labs
//     README.txt
//     runtime/node.exe    Node.js for Windows
//     app/                dist, scripts, courses, lab, package.json
//   exam-prep-windows-<version>.zip
//
// On Windows the package ships the node.exe that runs this script. On macOS and Linux it downloads
// the same Node.js version for Windows (x64) from nodejs.org and checks it against the published
// SHA-256. EXAM_PREP_NODE_EXE=<path to a node.exe> uses that file instead (no download).
//
// The server (scripts/serve-built.mjs) uses only Node's built-in modules, so no node_modules ship.
import { createHash } from 'node:crypto';
import { copyFileSync, cpSync, existsSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { writeZip } from './zip.mjs';

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const RELEASE = join(ROOT, 'release');
const NAME = 'Exam Prep';
const OUT = join(RELEASE, NAME);
const APP = join(OUT, 'app');
const { version } = JSON.parse(readFileSync(join(ROOT, 'package.json'), 'utf8'));
const ZIP = join(RELEASE, `exam-prep-windows-${version}.zip`);

if (!existsSync(join(ROOT, 'dist', 'index.html'))) {
  console.error('No built app in dist/. Run npm run build first (npm run package:win does both).');
  process.exit(1);
}

const sha256 = (data) => createHash('sha256').update(data).digest('hex');

async function download(url) {
  const res = await fetch(url);
  if (!res.ok) throw new Error(`${url} answered ${res.status}`);
  return Buffer.from(await res.arrayBuffer());
}

/** The node.exe to ship: a given file, this Node.js on Windows, or a checked download elsewhere. */
async function windowsNode() {
  if (process.env.EXAM_PREP_NODE_EXE) return resolve(process.env.EXAM_PREP_NODE_EXE);
  if (process.platform === 'win32') return process.execPath;

  const base = `https://nodejs.org/dist/${process.version}`;
  const name = 'win-x64/node.exe';
  const cached = join(RELEASE, '.cache', `node-${process.version}-win-x64.exe`);
  try {
    const sums = (await download(`${base}/SHASUMS256.txt`)).toString('utf8');
    const expected = sums.split('\n').find((line) => line.trim().endsWith(`  ${name}`))?.split(/\s+/)[0];
    if (!expected) throw new Error(`${base}/SHASUMS256.txt does not list ${name}`);
    if (existsSync(cached) && sha256(readFileSync(cached)) === expected) return cached;

    console.log(`Downloading Node.js ${process.version} for Windows (x64) from nodejs.org ...`);
    const exe = await download(`${base}/${name}`);
    if (sha256(exe) !== expected) throw new Error(`${base}/${name} does not match its published SHA-256`);
    mkdirSync(dirname(cached), { recursive: true });
    writeFileSync(cached, exe);
    return cached;
  } catch (err) {
    console.error(`Could not get node.exe for Windows: ${err.cause?.message ?? err.message}`);
    console.error('Download it yourself and run this again with EXAM_PREP_NODE_EXE set to its path.');
    process.exit(1);
  }
}

const nodeExe = await windowsNode();
if (!existsSync(nodeExe) || readFileSync(nodeExe).subarray(0, 2).toString('latin1') !== 'MZ') {
  console.error(`${nodeExe} is not a Windows program.`);
  process.exit(1);
}

rmSync(OUT, { recursive: true, force: true });
rmSync(ZIP, { force: true });
mkdirSync(join(OUT, 'runtime'), { recursive: true });
mkdirSync(APP, { recursive: true });

copyFileSync(nodeExe, join(OUT, 'runtime', 'node.exe'));
for (const dir of ['dist', 'scripts', 'courses', 'lab']) cpSync(join(ROOT, dir), join(APP, dir), { recursive: true });
copyFileSync(join(ROOT, 'package.json'), join(APP, 'package.json'));

const crlf = (lines) => lines.join('\r\n') + '\r\n';

writeFileSync(
  join(OUT, 'launch.bat'),
  crlf([
    '@echo off',
    'title Exam Prep',
    'if not exist "%~dp0runtime\\node.exe" goto :incomplete',
    'cd /d "%~dp0app"',
    '"%~dp0runtime\\node.exe" "%~dp0app\\scripts\\serve-built.mjs"',
    'rem The app waits for a key itself when it cannot start (exit code 1). Anything higher means',
    'rem node.exe itself failed, so keep the window open for the message.',
    'if errorlevel 2 pause',
    'exit /b',
    '',
    ':incomplete',
    'echo This folder is incomplete: runtime\\node.exe is missing.',
    'echo.',
    'echo If you started launch.bat from inside the ZIP file, unzip the whole "Exam Prep" folder',
    'echo first (right-click the ZIP, Extract All) and start launch.bat from there.',
    'echo.',
    'pause',
    'exit /b 1',
  ]),
);

writeFileSync(
  join(OUT, 'launch-admin.bat'),
  crlf([
    '@echo off',
    'rem Hyper-V labs need the app started elevated. This asks Windows for administrator rights.',
    'set "EP_START=%~dp0launch.bat"',
    'powershell -NoProfile -Command "Start-Process -FilePath $env:EP_START -Verb RunAs"',
  ]),
);

writeFileSync(
  join(OUT, 'README.txt'),
  crlf([
    `Exam Prep ${version} for Windows`,
    '',
    'Unzip the whole folder, then double-click "launch.bat". The app opens in your browser at',
    'http://127.0.0.1:5173/. Nothing needs installing: the folder brings its own Node.js.',
    'Keep the black window open while you study; close it to stop the app.',
    'Your progress is stored in the browser (export it from Settings to keep a copy).',
    '',
    'Questions, lessons and mock exams need nothing else.',
    'Lab machines need the OpenSSH client (built into Windows 10 and 11) and an ssh key.',
    'Hyper-V labs: use "launch-admin.bat".',
    'AWS lab tasks need the AWS CLI v2. They build real resources that cost money: read',
    'Guides > AWS lab setup in the app first.',
  ]),
);

const { files, bytes } = writeZip(ZIP, OUT, NAME);

console.log(`Package folder: ${OUT}`);
console.log(`ZIP:            ${ZIP} (${files} files, ${(bytes / 1024 / 1024).toFixed(1)} MB)`);
