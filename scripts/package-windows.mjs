// Builds the Windows package: a folder (and a ZIP of it) that runs the built app with its own
// node.exe, so nothing needs installing on the PC that runs it.
//
//   npm run package:win          (builds first, then packages)
//
// Output, in release/:
//   Exam Prep/
//     Start Exam Prep.cmd                    double-click to start
//     Start Exam Prep as administrator.cmd   for Hyper-V labs
//     runtime/node.exe                       the node.exe that ran this script
//     app/                                   dist, scripts, courses, lab, package.json
//   exam-prep-windows-<version>.zip
//
// The server (scripts/serve-built.mjs) uses only Node's built-in modules, so no node_modules ship.
import { execFileSync } from 'node:child_process';
import { copyFileSync, cpSync, existsSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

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
if (process.platform !== 'win32') {
  console.error('Run this on Windows: the package ships the node.exe that runs this script.');
  process.exit(1);
}

rmSync(OUT, { recursive: true, force: true });
rmSync(ZIP, { force: true });
mkdirSync(join(OUT, 'runtime'), { recursive: true });
mkdirSync(APP, { recursive: true });

copyFileSync(process.execPath, join(OUT, 'runtime', 'node.exe'));
for (const dir of ['dist', 'scripts', 'courses', 'lab']) cpSync(join(ROOT, dir), join(APP, dir), { recursive: true });
copyFileSync(join(ROOT, 'package.json'), join(APP, 'package.json'));

const crlf = (lines) => lines.join('\r\n') + '\r\n';

writeFileSync(
  join(OUT, 'Start Exam Prep.cmd'),
  crlf([
    '@echo off',
    'title Exam Prep',
    'cd /d "%~dp0app"',
    '"%~dp0runtime\\node.exe" "%~dp0app\\scripts\\serve-built.mjs"',
  ]),
);

writeFileSync(
  join(OUT, 'Start Exam Prep as administrator.cmd'),
  crlf([
    '@echo off',
    'rem Hyper-V labs need the app started elevated. This asks Windows for administrator rights.',
    'set "EP_START=%~dp0Start Exam Prep.cmd"',
    'powershell -NoProfile -Command "Start-Process -FilePath $env:EP_START -Verb RunAs"',
  ]),
);

writeFileSync(
  join(OUT, 'README.txt'),
  crlf([
    `Exam Prep ${version} for Windows`,
    '',
    'Double-click "Start Exam Prep.cmd". The app opens in your browser at http://127.0.0.1:5173/.',
    'Keep the black window open while you study; close it to stop the app.',
    'Your progress is stored in the browser (export it from Settings to keep a copy).',
    '',
    'Questions, lessons and mock exams need nothing else.',
    'Lab machines need the OpenSSH client (built into Windows 10 and 11) and an ssh key.',
    'Hyper-V labs: use "Start Exam Prep as administrator.cmd".',
    'AWS lab tasks need the AWS CLI v2. They build real resources that cost money: read',
    'Guides > AWS lab setup in the app first.',
  ]),
);

// Windows 10 and 11 ship bsdtar as tar.exe, which writes ZIP files with -a.
const tar = join(process.env.SystemRoot || 'C:\\Windows', 'System32', 'tar.exe');
execFileSync(tar, ['-a', '-c', '-f', ZIP, NAME], { cwd: RELEASE, stdio: 'inherit' });

console.log(`Package folder: ${OUT}`);
console.log(`ZIP:            ${ZIP}`);
