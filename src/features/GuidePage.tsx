import { useParams } from 'react-router-dom';
import { guideById } from '../content';
import { Markdown } from '../components/Markdown';
import { PageHeader } from '../components/ui';
import { LabSetupWizard } from './LabSetupWizard';
import { AwsLabSetup } from './AwsLabSetup';
import { hasAwsLab } from '../course';

export function GuidePage() {
  const { id = '' } = useParams();
  const guide = guideById(id);
  if (!guide) return <p>This guide is not available yet.</p>;
  return (
    <>
      <PageHeader title={guide.title} />
      {guide.id === 'lab-setup' && (hasAwsLab ? <AwsLabSetup /> : <LabSetupWizard />)}
      <article className="card prose">
        <Markdown>{guide.body}</Markdown>
      </article>
    </>
  );
}
