// First-boot settings (cloud-init) for VMs made from a cloud image on platforms other than
// Proxmox, which has its own cloud-init support. Every value placed in the YAML here comes from a
// validated config: IPv4 addresses, a number, a node name, and a public key reduced to two fields.
import { gzipSync } from 'node:zlib';
import { ipOf } from './common.mjs';

/** The key type and key of a public key line, without its free-text comment. */
const bareKey = (pubLine) => pubLine.trim().split(/\s+/).slice(0, 2).join(' ');

export const instanceId = (c, key) => `${c.course.labTag}-${key}`;

/** The image's own user (ubuntu, rocky, ...: it may use sudo without a password) gets this PC's key. */
export function userData(c, key, pubLine) {
  // A course that runs on several systems names its own login, so it is the same on each of them.
  if (c.course.os?.ownUser) {
    return `#cloud-config
hostname: ${key}
preserve_hostname: false
users:
  - name: ${c.course.os.user}
    gecos: Lab user
    groups: [wheel]
    sudo: "ALL=(ALL) NOPASSWD:ALL"
    shell: /bin/bash
    lock_passwd: true
    ssh_authorized_keys:
      - ${bareKey(pubLine)} lab-pc
ssh_pwauth: false
`;
  }
  return `#cloud-config
hostname: ${key}
preserve_hostname: false
users:
  - default
ssh_authorized_keys:
  - ${bareKey(pubLine)} lab-pc
ssh_pwauth: false
`;
}

// Network config version 2. The cloud image has one NIC; its name differs per hypervisor (eth0,
// ens192, ...), so the match takes any name starting with "e".
export function networkConfig(c, key, indent = '') {
  return [
    'version: 2',
    'ethernets:',
    '  lab0:',
    '    match:',
    '      name: "e*"',
    '    dhcp4: false',
    '    dhcp6: false',
    `    addresses: [${ipOf(c, key)}/${c.prefix}]`,
    '    routes:',
    '      - to: default',
    `        via: ${c.gateway}`,
    '    nameservers:',
    `      addresses: [${c.dns}]`,
    '',
  ]
    .map((l) => (l ? indent + l : l))
    .join('\n');
}

/** The three files of a NoCloud seed (a small disk labelled CIDATA), as Hyper-V VMs get them. */
export function noCloudSeed(c, key, pubLine) {
  return {
    'meta-data': `instance-id: ${instanceId(c, key)}\nlocal-hostname: ${key}\n`,
    'user-data': userData(c, key, pubLine),
    'network-config': networkConfig(c, key),
  };
}

/** VMware reads its settings from the VM's guestinfo.* values, where the network lives inside the metadata. */
export function vmwareMetadata(c, key) {
  return `instance-id: ${instanceId(c, key)}\nlocal-hostname: ${key}\nnetwork:\n${networkConfig(c, key, '  ')}`;
}

const gzB64 = (text) => gzipSync(Buffer.from(text, 'utf8')).toString('base64');

/** guestinfo key/value pairs for one VM. They hold this PC's public key, never a secret. */
export function guestinfo(c, key, pubLine) {
  return {
    'guestinfo.metadata': gzB64(vmwareMetadata(c, key)),
    'guestinfo.metadata.encoding': 'gzip+base64',
    'guestinfo.userdata': gzB64(userData(c, key, pubLine)),
    'guestinfo.userdata.encoding': 'gzip+base64',
  };
}
