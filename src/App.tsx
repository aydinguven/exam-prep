import { NavLink, Route, Routes } from 'react-router-dom';
import { cards, questions, tasks } from './content';
import { course, courses, examBasis, hasLab, hasTasks, leaveCourse, switchCourse } from './course';
import { isDue } from './lib/srs';
import { useProgress } from './lib/store';
import { daysBetween } from './lib/plan';
import { todayISO } from './lib/store';
import { Dashboard } from './features/Dashboard';
import { PlanPage } from './features/PlanPage';
import { LessonList, LessonPage } from './features/Lessons';
import { TaskList } from './features/TaskList';
import { TaskPage } from './features/TaskPage';
import { CardsPage } from './features/CardsPage';
import { ExamList, ExamPage } from './features/Exams';
import { QuestionsPage } from './features/Questions';
import { GuidePage } from './features/GuidePage';
import { SettingsPage } from './features/SettingsPage';
import { DocsPage } from './features/DocsPage';
import { TerminalDock, TerminalNavButton } from './features/TerminalDock';
import { LabPowerNav } from './components/LabPower';

export function App() {
  const p = useProgress();
  const due = cards.filter((c) => isDue(p.cards[c.id])).length;
  const daysLeft = p.settings.examDate ? daysBetween(todayISO(), p.settings.examDate) : null;

  return (
    <div className="shell">
      <nav className="sidebar">
        <div className="brand">
          <strong>{course.name}</strong>
          <span className="muted">{examBasis(course)}</span>
          {courses.length > 1 && (
            <select
              className="course-switch"
              aria-label="Course"
              value={course.id}
              onChange={(e) => (e.target.value === '' ? leaveCourse() : switchCourse(e.target.value))}
            >
              {courses.map((c) => (
                <option key={c.id} value={c.id}>
                  {c.name}
                </option>
              ))}
              <option value="">All courses ...</option>
            </select>
          )}
        </div>
        <NavLink to="/" end>
          Dashboard
        </NavLink>
        <NavLink to="/plan">Study plan</NavLink>
        <NavLink to="/learn">Lessons</NavLink>
        {(hasTasks || tasks.length > 0) && <NavLink to="/tasks">Tasks</NavLink>}
        {questions.length > 0 && <NavLink to="/questions">Questions</NavLink>}
        <NavLink to="/cards">
          Speed cards {due > 0 && <span className="badge">{due}</span>}
        </NavLink>
        <NavLink to="/exams">Mock exams</NavLink>
        <NavLink to="/docs">Official docs</NavLink>
        <div className="nav-gap" />
        {course.guides.map((g) => (
          <NavLink key={g.id} to={`/guide/${g.id}`}>
            {g.label}
          </NavLink>
        ))}
        {hasLab && <TerminalNavButton />}
        <NavLink to="/settings">Settings</NavLink>
        {hasLab && <LabPowerNav />}
        {daysLeft !== null && (
          <div className="countdown">
            <strong>{daysLeft < 0 ? 0 : daysLeft}</strong>
            <span>{daysLeft === 1 ? 'day to exam' : 'days to exam'}</span>
          </div>
        )}
      </nav>
      <main className="main">
        <Routes>
          <Route path="/" element={<Dashboard />} />
          <Route path="/plan" element={<PlanPage />} />
          <Route path="/learn" element={<LessonList />} />
          <Route path="/learn/:id" element={<LessonPage />} />
          <Route path="/tasks" element={<TaskList />} />
          <Route path="/tasks/:id" element={<TaskPage />} />
          <Route path="/questions" element={<QuestionsPage />} />
          <Route path="/cards" element={<CardsPage />} />
          <Route path="/exams" element={<ExamList />} />
          <Route path="/exams/:id" element={<ExamPage />} />
          <Route path="/docs" element={<DocsPage />} />
          <Route path="/guide/:id" element={<GuidePage />} />
          <Route path="/settings" element={<SettingsPage />} />
          <Route path="*" element={<p>Page not found.</p>} />
        </Routes>
      </main>
      {hasLab && <TerminalDock />}
    </div>
  );
}
