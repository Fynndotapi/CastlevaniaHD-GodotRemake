// Minimal STFS (LIVE/PIRS/CON) lister/extractor. Node >=18, no deps.
// Usage: node stfs_extract.mjs PKGFILE [OUTDIR]   (no OUTDIR = list only)
// PKGFILE = the raw STFS file (unzip the XBLA zip first, outside the repo).
import fs from 'fs'; import path from 'path';
const [src, out] = process.argv.slice(2);
const fd = fs.openSync(src, 'r');
const rd = (pos, n) => { const b = Buffer.alloc(n); fs.readSync(fd, b, 0, n, pos); return b; };
const h = rd(0, 0x1000);
const magic = h.toString('ascii', 0, 4);
if (!['LIVE', 'PIRS', 'CON '].includes(magic)) throw new Error('not STFS: ' + magic);
const base = (h.readUInt32BE(0x340) + 0xFFF) & 0xFFFFF000;
const sep = h[0x379 + 2], shift = sep & 1 ? 0 : 1;
const ftBlocks = h.readUInt16LE(0x379 + 3), ftStart = h.readUIntLE(0x379 + 5, 3);
console.log(magic, 'title', h.toString('hex', 0x360, 0x364), 'type', h.toString('hex', 0x344, 0x348), 'sep', sep, 'ft', ftStart, ftBlocks);
const off = n => {
  let b = n + (((Math.floor(n / 0xAA)) + 1) << shift);
  if (n >= 0xAA) b += (Math.floor(n / 0x70E4) + 1) << shift;
  if (n >= 0x70E4) b += 1 << shift;
  return base + b * 0x1000;
};
const blk = n => rd(off(n), 0x1000);
const ft = Buffer.concat([...Array(ftBlocks).keys()].map(i => blk(ftStart + i)));
const ents = [];
for (let i = 0; i + 0x40 <= ft.length; i += 0x40) {
  const e = ft.subarray(i, i + 0x40), ln = e[0x28] & 0x3F; if (!ln) break;
  ents.push({ name: e.toString('ascii', 0, ln), consec: !!(e[0x28] & 0x40), dir: !!(e[0x28] & 0x80),
    n: e.readUIntLE(0x29, 3), start: e.readUIntLE(0x2F, 3), parent: e.readInt16BE(0x32), size: e.readUInt32BE(0x34) });
}
const full = i => { const p = []; while (i !== -1) { p.unshift(ents[i].name); i = ents[i].parent; } return p.join('/'); };
ents.forEach((e, i) => {
  const p = full(i); console.log(e.dir ? 'D' : 'F', p, e.size);
  if (out && !e.dir) {
    if (!e.consec && e.n > 1) { console.log('  !! non-consecutive, skipped'); return; }
    const dst = path.join(out, p); fs.mkdirSync(path.dirname(dst), { recursive: true });
    const o = fs.openSync(dst, 'w'); let left = e.size;
    for (let k = 0; k < e.n && left > 0; k++) { const b = blk(e.start + k); const m = Math.min(left, 0x1000); fs.writeSync(o, b, 0, m); left -= m; }
    fs.closeSync(o);
  }
});
