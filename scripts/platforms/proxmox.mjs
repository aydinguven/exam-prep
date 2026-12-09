// Proxmox VE: the platform the lab was first written for. The work is done by scripts that run on
// the Proxmox host itself (lab/proxmox/, sent over ssh by scripts/lab-provision.mjs).
import { getLabState, runProvisionStep, validateProvisionConfig } from '../lab-provision.mjs';
import { NETWORK_FIELDS } from './fields.mjs';

export const meta = {
  id: 'proxmox',
  label: 'Proxmox VE',
  host: 'the Proxmox host',
  intro: 'Creates the three VMs on a Proxmox VE host, from this PC over ssh as root.',
  fields: [
    { key: 'proxmoxHost', label: 'Proxmox host (ssh)', hint: 'root@192.168.1.10', wide: true },
    ...NETWORK_FIELDS,
    { key: 'storage', label: 'VM disk storage', def: 'local-lvm', advanced: true },
    { key: 'bridge', label: 'Network bridge', def: 'vmbr0', advanced: true },
    { key: 'idTemplate', label: 'Template VM id', advanced: true },
    { key: 'idCp1', label: 'cp1 VM id', advanced: true },
    { key: 'idW1', label: 'w1 VM id', advanced: true },
    { key: 'idW2', label: 'w2 VM id', advanced: true },
  ],
  advancedSummary: 'Storage, bridge and VM ids (defaults fit most installs)',
  fieldsHint: "Pick three addresses your router's DHCP will not hand out. On the Proxmox host, pvesm status lists storages.",
  required: ['proxmoxHost'],
  secret: { label: 'Root password of the Proxmox host', optional: true },
  steps: ['check', 'create', 'verify', 'connect'],
  /** detached: the create run lives on the host and survives this PC; adopt: the host remembers the lab's settings. */
  image: 'qcow2',
  imageHint: '/var/lib/vz/template/rhel-10-x86_64-kvm.qcow2 (a file on the Proxmox host)',
  caps: { create: true, destroy: true, power: true, snapshots: true, template: true, detached: true, adopt: true, extraDisks: true },
};

export const validate = validateProvisionConfig;
export const getState = (course, c, signal, secrets) => getLabState(course, c, signal, secrets);
export const runStep = (course, step, c, onChunk, signal, extras, secrets) =>
  runProvisionStep(course, step, c, onChunk, signal, extras, secrets);
