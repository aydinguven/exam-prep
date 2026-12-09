import { StrictMode } from 'react';
import { createRoot } from 'react-dom/client';
import { HashRouter } from 'react-router-dom';
import { course, hasCourse } from './course';
import { CoursePicker } from './features/CoursePicker';
import './styles.css';

const root = createRoot(document.getElementById('root')!);

if (hasCourse) {
  document.title = course.name;
  // Loaded only once a course is known: the app's modules read that course's content and progress as they load.
  const { App } = await import('./App');
  root.render(
    <StrictMode>
      <HashRouter basename={`/${course.id}`}>
        <App />
      </HashRouter>
    </StrictMode>,
  );
} else {
  root.render(
    <StrictMode>
      <CoursePicker />
    </StrictMode>,
  );
}
