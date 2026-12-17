// Writes a ZIP file with Node's built-in modules only, so packaging works the same on Windows,
// macOS and Linux without a zip program. Files are deflated; names are UTF-8 with forward slashes.
// No ZIP64: each file and the whole archive must stay under 4 GB, and under 65535 entries.
import { readdirSync, readFileSync, statSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { crc32, deflateRawSync } from 'node:zlib';

/** All files under dir, as paths relative to it with forward slashes, sorted. */
function listFiles(dir, prefix = '') {
  const out = [];
  for (const entry of readdirSync(dir, { withFileTypes: true }).sort((a, b) => (a.name < b.name ? -1 : 1))) {
    const rel = prefix ? `${prefix}/${entry.name}` : entry.name;
    if (entry.isDirectory()) out.push(...listFiles(join(dir, entry.name), rel));
    else if (entry.isFile()) out.push(rel);
  }
  return out;
}

/** The time as MS-DOS date and time fields (local time, two-second steps, not before 1980). */
function dosDateTime(date) {
  const year = Math.max(date.getFullYear(), 1980);
  return {
    time: (date.getHours() << 11) | (date.getMinutes() << 5) | (date.getSeconds() >> 1),
    date: ((year - 1980) << 9) | ((date.getMonth() + 1) << 5) | date.getDate(),
  };
}

/**
 * Writes zipPath with every file under dir, each stored below the folder name `root`.
 * Returns how many files went in and the size of the ZIP in bytes.
 */
export function writeZip(zipPath, dir, root) {
  const names = listFiles(dir);
  if (names.length > 0xfffe) throw new Error(`Too many files for a ZIP without ZIP64: ${names.length}`);
  const parts = [];
  const central = [];
  let offset = 0;

  for (const rel of names) {
    const path = join(dir, rel);
    const data = readFileSync(path);
    const packed = deflateRawSync(data, { level: 9 });
    const stored = packed.length >= data.length;
    const body = stored ? data : packed;
    const name = Buffer.from(`${root}/${rel}`, 'utf8');
    const { time, date } = dosDateTime(statSync(path).mtime);
    if (data.length > 0xfffffffe) throw new Error(`Too large for a ZIP without ZIP64: ${rel}`);

    // Shared by the local header (from offset 4) and the central entry (from offset 6):
    // version needed, flags (bit 11: UTF-8 names), method, time, date, CRC, sizes, name length.
    const fields = Buffer.alloc(24);
    fields.writeUInt16LE(20, 0);
    fields.writeUInt16LE(0x0800, 2);
    fields.writeUInt16LE(stored ? 0 : 8, 4);
    fields.writeUInt16LE(time, 6);
    fields.writeUInt16LE(date, 8);
    fields.writeUInt32LE(crc32(data), 10);
    fields.writeUInt32LE(body.length, 14);
    fields.writeUInt32LE(data.length, 18);
    fields.writeUInt16LE(name.length, 22);

    const local = Buffer.alloc(30);
    local.writeUInt32LE(0x04034b50, 0);
    fields.copy(local, 4);
    parts.push(local, name, body);

    const entry = Buffer.alloc(46);
    entry.writeUInt32LE(0x02014b50, 0);
    entry.writeUInt16LE(20, 4);
    fields.copy(entry, 6);
    entry.writeUInt32LE(offset, 42);
    central.push(entry, name);

    offset += local.length + name.length + body.length;
  }

  const centralSize = central.reduce((sum, part) => sum + part.length, 0);
  if (offset + centralSize > 0xfffffffe) throw new Error('Too large for a ZIP without ZIP64');
  const end = Buffer.alloc(22);
  end.writeUInt32LE(0x06054b50, 0);
  end.writeUInt16LE(names.length, 8);
  end.writeUInt16LE(names.length, 10);
  end.writeUInt32LE(centralSize, 12);
  end.writeUInt32LE(offset, 16);

  const zip = Buffer.concat([...parts, ...central, end]);
  writeFileSync(zipPath, zip);
  return { files: names.length, bytes: zip.length };
}
