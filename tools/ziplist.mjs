// Lists (or extracts, with a name) entries of a remote zip using HTTP range requests.
// usage: node ziplist.mjs <url> [entryName outFile]
import fs from 'node:fs'; import zlib from 'node:zlib';
const [url, name, out] = process.argv.slice(2);
const range = async (a, b) => { const r = await fetch(url, { headers: { Range: `bytes=${a}-${b}` } }); if (r.status !== 206) throw new Error('no range ' + r.status); return Buffer.from(await r.arrayBuffer()); };
const size = Number((await fetch(url, { method: 'HEAD' })).headers.get('content-length'));
const tail = await range(size - 65600, size - 1); const e = tail.lastIndexOf(Buffer.from([0x50, 0x4b, 5, 6]));
const cd = await range(tail.readUInt32LE(e + 16), tail.readUInt32LE(e + 16) + tail.readUInt32LE(e + 12) - 1);
for (let p = 0; p < cd.length;) {
  const c = cd.readUInt32LE(p + 20), u = cd.readUInt32LE(p + 24), nl = cd.readUInt16LE(p + 28), n = cd.toString('utf8', p + 46, p + 46 + nl), off = cd.readUInt32LE(p + 42), crc = cd.readUInt32LE(p + 16), m = cd.readUInt16LE(p + 10);
  if (!name) { if (/windows|version/.test(n)) console.log(n, (c / 1e6).toFixed(1) + 'MB', (u / 1e6).toFixed(1) + 'MB'); }
  else if (n === name) {
    const h = await range(off, off + 29); const s = off + 30 + h.readUInt16LE(26) + h.readUInt16LE(28); const N = Math.ceil(c / 4e6); const parts = new Array(N); let next = 0;
    await Promise.all(Array.from({ length: 6 }, async () => { while (next < N) { const i = next++; for (let t = 0; ; t++) { try { parts[i] = await range(s + i * 4e6, Math.min(s + (i + 1) * 4e6, s + c) - 1); break; } catch (x) { if (t > 8) throw x; await new Promise(r => setTimeout(r, 1500)); } } } }));
    const raw = Buffer.concat(parts); const d = m ? zlib.inflateRawSync(raw) : raw; if (zlib.crc32(d) !== crc) throw new Error('CRC mismatch'); fs.writeFileSync(out, d); console.log('ok', n, d.length);
  }
  p += 46 + nl + cd.readUInt16LE(p + 30) + cd.readUInt16LE(p + 32);
}
