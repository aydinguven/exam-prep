// Copies a course's lab folder to cp1 and installs its command there.
//   npm run sync-lab -- <course> <user@ip-of-cp1>
import { listCourseIds, loadCourse } from './courses.mjs';
import { syncLabToHost, validateHost } from './lab-bridge.mjs';

const [courseId = process.env.COURSE ?? '', host = process.env.LAB_HOST ?? ''] = process.argv.slice(2);

if (!listCourseIds().includes(courseId) || !validateHost(host)) {
  console.error('Usage: npm run sync-lab -- <course> <user@ip-of-cp1>');
  console.error(`Courses: ${listCourseIds().join(', ')}`);
  process.exit(1);
}

const course = loadCourse(courseId);
if (!course.hasLab) {
  console.error(`${course.name} has no lab to sync.`);
  process.exit(1);
}
console.log(`Syncing the ${course.name} lab to ${host}:~/${course.remoteLabDir} ...`);
const res = await syncLabToHost(course, host, (stream, text) => {
  (stream === 'stderr' ? process.stderr : process.stdout).write(text);
});

if (!res.ok) {
  console.error(`Sync failed (exit ${res.exitCode}).`);
  process.exit(res.exitCode || 1);
}

console.log(`Synced (${res.hash}).`);
