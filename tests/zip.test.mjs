// The ZIP writer of the Windows package: what goes in must come out of a standard reader's view
// of the file (central directory, local headers, deflate, CRC).
import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { crc32, inflateRawSync } from 'node:zlib';
import { writeZip } from '../scripts/zip.mjs';

/** Reads a ZIP the way an unzip program does: from the end record through the central directory. */
function readZip(zip) {
  const end = zip.length - 22;
  assert.equal(zip.readUInt32LE(end), 0x06054b50);
  const files = {};
  let at = zip.readUInt32LE(end + 16);
  for (let i = 0; i < zip.readUInt16LE(end + 10); i++) {
    assert.equal(zip.readUInt32LE(at), 0x02014b50);
    const method = zip.readUInt16LE(at + 10);
    const packedSize = zip.readUInt32LE(at + 20);
    const nameLength = zip.readUInt16LE(at + 28);
    const local = zip.readUInt32LE(at + 42);
    const name = zip.toString('utf8', at + 46, at + 46 + nameLength);
    assert.equal(zip.readUInt32LE(local), 0x04034b50);
    assert.equal(zip.toString('utf8', local + 30, local + 30 + nameLength), name);
    const start = local + 30 + nameLength + zip.readUInt16LE(local + 28);
    const body = zip.subarray(start, start + packedSize);
    const data = method === 8 ? inflateRawSync(body) : Buffer.from(body);
    assert.equal(crc32(data), zip.readUInt32LE(at + 16), name);
    assert.equal(data.length, zip.readUInt32LE(at + 24), name);
    files[name] = data;
    at += 46 + nameLength;
  }
  return files;
}

describe('zip writer', () => {
  it('stores every file of a folder under the root name, readable again', () => {
    const dir = mkdtempSync(join(tmpdir(), 'exam-prep-zip-'));
    try {
      const src = join(dir, 'src');
      mkdirSync(join(src, 'app', 'deep'), { recursive: true });
      const random = Buffer.from(Array.from({ length: 4096 }, (_, i) => (i * 7919 + (i >> 3)) % 251));
      const want = {
        'Exam Prep/launch.bat': Buffer.from('@echo off\r\n'),
        'Exam Prep/app/empty.txt': Buffer.alloc(0),
        'Exam Prep/app/deep/text.txt': Buffer.from('the same line\n'.repeat(500)),
        'Exam Prep/app/deep/çalışma ö.bin': random,
      };
      for (const [name, data] of Object.entries(want)) writeFileSync(join(src, ...name.split('/').slice(1)), data);

      const zipPath = join(dir, 'out.zip');
      const { files, bytes } = writeZip(zipPath, src, 'Exam Prep');
      const zip = readFileSync(zipPath);
      assert.equal(files, 4);
      assert.equal(bytes, zip.length);
      const got = readZip(zip);
      assert.deepEqual(Object.keys(got).sort(), Object.keys(want).sort());
      for (const [name, data] of Object.entries(want)) assert.ok(got[name].equals(data), name);
      // Text that repeats is deflated, so the whole file is far smaller than its content.
      assert.ok(zip.length < 7000 + random.length);
    } finally {
      rmSync(dir, { recursive: true, force: true });
    }
  });
});
