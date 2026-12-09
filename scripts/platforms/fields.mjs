// Form fields several platforms share. `def` is the value used until the user types another;
// fields without one take the course's own default (course.json "lab") or start empty.

/** For platforms that give the VMs their network settings. */
export const NETWORK_FIELDS = [
  { key: 'gateway', label: 'LAN gateway', def: '192.168.1.1' },
  { key: 'dns', label: 'DNS server', def: '192.168.1.1' },
  { key: 'ipCp1', label: 'cp1 address' },
  { key: 'ipW1', label: 'w1 address' },
  { key: 'ipW2', label: 'w2 address' },
  { key: 'prefix', label: 'Netmask length', def: '24', advanced: true },
];
