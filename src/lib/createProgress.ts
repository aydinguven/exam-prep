// Reads the output of a create run (lab/proxmox/create-lab.sh, or the same lines printed by the
// other platforms in scripts/platforms/) and says how far each part has come.
// It always parses the whole log so far, because the script writes some lines in pieces.
// tests/core.test.mjs checks that the phrases used here still exist in the script.

export type ProgressPhase = 'pending' | 'working' | 'done' | 'error';

export interface ProgressItem {
  key: string;
  label: string;
  phase: ProgressPhase;
  text: string;
}

export interface CreateProgress {
  items: ProgressItem[];
  finished: boolean;
  error: string | null;
}

export interface ProgressVm {
  key: string;
  id: string;
  ip: string;
}

export function parseCreateProgress(log: string, templateId: string, vms: ProgressVm[]): CreateProgress {
  const finished = log.includes('Lab VMs are ready');
  // Not anchored to a line start: the script's "Waiting for ... ...." dots have no newline before an error.
  const errorMatch = /ERROR: (.+)$/m.exec(log);
  const at = (text: string) => log.indexOf(text);

  const firstVmLine = Math.min(
    ...vms.flatMap((v) => [at(`Creating ${v.key} (${v.id})`), at(`VM ${v.id} (${v.key}) exists`)]).filter((i) => i >= 0),
    Infinity,
  );

  const image: ProgressItem = { key: 'image', label: 'Cloud image and template', phase: 'pending', text: 'waiting' };
  const download = Math.max(at('Downloading Ubuntu'), log.search(/Downloading .* cloud image/));
  const building = at(`Creating template ${templateId}`);
  if (at(`Template ${templateId} exists`) >= 0) {
    image.phase = 'done';
    image.text = 'template already there, reused';
  } else if (building >= 0) {
    const built = firstVmLine < Infinity;
    image.phase = built ? 'done' : 'working';
    image.text = built ? 'template built' : 'building the template';
  } else if (download >= 0) {
    const percents = [...log.slice(download).matchAll(/(\d{1,3})%/g)];
    const pct = percents.length ? Math.min(100, Number(percents[percents.length - 1][1])) : null;
    image.phase = 'working';
    image.text = pct === null ? 'downloading (about 600 MB)' : `downloading, ${pct}%`;
  }

  const firstWait = at('Waiting for ');
  const items = vms.map((v, i): ProgressItem => {
    const item: ProgressItem = { key: v.key, label: v.key, phase: 'pending', text: 'waiting' };
    const existed = at(`VM ${v.id} (${v.key}) exists`) >= 0;
    const cloning = at(`Creating ${v.key} (${v.id})`);
    if (!existed && cloning < 0) return item;

    const wait = at(`Waiting for ${v.ip} `);
    const setup = at(`Setting up names and keys on ${v.ip}`);
    const next = vms[i + 1];
    const setupOver = finished || (next ? at(`Setting up names and keys on ${next.ip}`) >= 0 : false);
    const prefix = existed ? 'already existed; ' : '';
    item.phase = 'working';
    if (setup >= 0) {
      item.phase = setupOver ? 'done' : 'working';
      item.text = prefix + (setupOver ? 'ready' : 'setting up names and ssh keys');
    } else if (wait >= 0) {
      const line = log.slice(wait).split('\n')[0];
      const up = / up\s*$/.test(line);
      item.text = prefix + (up ? 'answers on ssh' : 'booting, waiting for ssh');
    } else if (existed) {
      item.text = 'already existed, kept';
    } else {
      // The clone is over once the script has moved on to the next VM or to the waiting loop.
      const movedOn = log.indexOf('\n', cloning) >= 0 && (firstWait >= 0 || vms.slice(i + 1).some((n) => at(`Creating ${n.key} (${n.id})`) >= 0 || at(`VM ${n.id} (${n.key}) exists`) >= 0));
      item.text = movedOn ? 'cloned and started' : 'cloning the disk';
    }
    return item;
  });

  // A platform that only prepares existing machines has no image to fetch: it passes no template id.
  const all = templateId ? [image, ...items] : items;
  if (errorMatch) {
    // Blame the VM the message names; else the part in flight; else the script stopped before it began.
    const named = vms.find((v) => new RegExp(`(^|[^0-9.])${v.ip.replace(/\./g, '\\.')}([^0-9]|$)`).test(errorMatch[1]));
    const culprit =
      (named && all.find((x) => x.key === named.key)) ??
      [...all].reverse().find((x) => x.phase === 'working') ??
      all.find((x) => x.phase === 'pending');
    if (culprit) culprit.phase = 'error';
  }
  return { items: all, finished, error: errorMatch ? errorMatch[1] : null };
}
