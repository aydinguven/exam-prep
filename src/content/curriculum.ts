// The curriculum of the active course, read from courses/<id>/course.json.
import { course } from '../course';
import type { Competency, Domain, DomainId } from './types';

export type { Competency, Domain };

export const EXAM = course.exam;

export const DOMAINS: Domain[] = course.domains;

export const EXAM_DOMAINS = DOMAINS.filter((d) => d.weight > 0);

export const domainById = (id: DomainId) => DOMAINS.find((d) => d.id === id)!;

export const competencyTitle = (id: string) => {
  for (const d of DOMAINS) {
    const c = d.competencies.find((x) => x.id === id);
    if (c) return c.title;
  }
  return id;
};

/** Sites the exam browser may open. */
export const ALLOWED_DOC_HOSTS = course.docs.hosts;
