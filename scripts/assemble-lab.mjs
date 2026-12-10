// Writes build/lab/<course>/: the folder that goes to cp1, for copying by hand or for a look.
//   npm run assemble-lab            every course
//   npm run assemble-lab -- <course>   one course
import { assembleLab, computeLabHash, coursesFromArgs } from './courses.mjs';

for (const course of coursesFromArgs().filter((c) => c.hasLab)) {
  console.log(`${course.id}: ${assembleLab(course)} (${computeLabHash(course)})`);
}
