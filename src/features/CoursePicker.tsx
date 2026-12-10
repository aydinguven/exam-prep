import { courses, examBasis, switchCourse } from '../course';

/** Shown when the address names no course. Each course keeps its own progress and its own lab. */
export function CoursePicker() {
  return (
    <main className="course-picker">
      <h1>Exam prep</h1>
      <p className="muted">Choose a course. Each one keeps its own progress, study plan and lab settings.</p>
      <div className="course-list">
        {courses.map((c) => (
          <button key={c.id} type="button" className="card course-card" onClick={() => switchCourse(c.id)}>
            <strong>{c.name}</strong>
            <span>{c.certification}</span>
            <span className="muted small">
              {examBasis(c)} · {c.exam.minutes} minutes · {c.exam.passMark}% to pass
              {c.lab === false && ' · no lab needed'}
            </span>
          </button>
        ))}
      </div>
    </main>
  );
}
