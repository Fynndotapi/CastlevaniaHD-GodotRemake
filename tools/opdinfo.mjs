// OPD (03 74 object param data) inspector.  node opdinfo.mjs file.opd
// Verified: header, 5-section table, strings, and sprite-part records of section 4 (see docs/SPRITES.md).
import fs from 'fs';
export function parseOpd(buf) {
  if (!((buf[0] === 3 && buf[1] === 0x74) || (buf[0] === 0 && buf[1] === 4))) throw new Error('not OPD'); // 03 74 = normal, 00 04 = newer tool version (p_final00 only)
  const total = buf.readUInt32BE(0x20), nsec = buf.readUInt16BE(0x18);
  const secs = []; for (let i = 0; i < nsec; i++) secs.push({ off: buf.readUInt32BE(0x24 + 8*i), size: buf.readUInt32BE(0x28 + 8*i) });
  const names = [...buf.toString('latin1').matchAll(/[A-Za-z0-9_]{3,}\.(?:col|csr|COL|CSR)/g)].map(m => m[0]);
  // Section 4: u16 N, 14-byte subheader, then entries = 42-byte header + u8 count + u16 + count*22-byte parts.
  const s4 = secs[3], b = buf.subarray(s4.off, s4.off + s4.size);
  const entries = []; let pos = 16, exact = false;
  // entry = 45-byte header (b[0]=len of optional name, b[+40]=nboxes, b[+42]=nparts) + nboxes*8 (i16 x,y; u16 w,h hit rect) + nparts*22
  while (pos + 45 <= b.length) {
    const nbox = b[pos + 40], count = b[pos + 42], parts = [], boxes = [];
    const end = pos + 45 + 8*nbox + 22*count; if (end > b.length) break;
    const nl = b[pos], name = nl > 0 && nl < 13 && /^[\x20-\x7e]+$/.test(b.toString('latin1', pos+1, pos+1+nl)) ? b.toString('latin1', pos+1, pos+1+nl) : null;
    for (let i = 0; i < nbox; i++) { const p = pos + 45 + 8*i; boxes.push({ x: b.readInt16BE(p), y: b.readInt16BE(p+2), w: b.readUInt16BE(p+4), h: b.readUInt16BE(p+6) }); }
    for (let i = 0; i < count; i++) { const p = pos + 45 + 8*nbox + 22*i;
      parts.push({ ox: b.readInt16BE(p), oy: b.readInt16BE(p+2), sheet: b.readUInt16BE(p+4), sx: b.readUInt16BE(p+6), sy: b.readUInt16BE(p+8), w: b.readUInt16BE(p+10), h: b.readUInt16BE(p+12), flag: b[p+15], layer: b[p+14] }); }
    // frame pivot (SPRITES.md "Frame pivot", exe 0x823d34e0): i16 at +0x21 / +0x23, subtracted from draw and box coords
    entries.push({ name, boxes, count, parts, pivot: { x: b.readInt16BE(pos + 0x21), y: b.readInt16BE(pos + 0x23) } }); pos = end;
  }
  exact = pos === b.length;
  // Section 3: u16 n, u8 recsize(38), 13 pad, then n records: [u8 len][name<=12] ... (one per .csr sheet; sheet index in parts = record index)
  const s3 = buf.subarray(secs[2].off, secs[2].off + secs[2].size), nsheet = s3.readUInt16BE(0), rs3 = s3[2], sheets = [];
  for (let i = 0; i < nsheet; i++) { const p = 16 + rs3*i; sheets.push(s3.toString('latin1', p+1, p+1+s3[p])); }
  // Section 5: u16 n, u8 recsize(39), u8 stepsize(21), pad to 16, then n anims: 39-byte header ([u8 len][name], u8 nsteps @+34) + nsteps*21
  // step: u16 frame (index into section-4 entries), u16 duration (ticks); remaining step bytes are constant.
  const s5 = buf.subarray(secs[4].off, secs[4].off + secs[4].size), anims = [];
  let q = 16; const rs5 = s5[2] || 39, ss5 = s5[3] || 21;
  while (q + rs5 <= s5.length) { const n = s5[q + 34], e = q + rs5 + ss5*n; if (e > s5.length) break;
    const nl = s5[q], nm = s5.toString('latin1', q+1, q+1+nl).replace(/[^\x20-\x7e]/g, ''); const steps = [];
    for (let i = 0; i < n; i++) { const p = q + rs5 + ss5*i; steps.push({ frame: s5.readUInt16BE(p), dur: s5.readUInt16BE(p+2) }); }
    anims.push({ name: nm, steps }); q = e; }
  return { total, secs, names, N: b.readUInt16BE(0), entries, s4exact: exact, sheets, anims, s5exact: q === s5.length };
}
if (process.argv[1].endsWith('opdinfo.mjs')) {
  const buf = fs.readFileSync(process.argv[2]); const o = parseOpd(buf);
  if (process.argv[3] === '--json') { console.log(JSON.stringify({ sheets: o.sheets, frames: o.entries, anims: o.anims })); process.exit(0); }
  console.log(`size ${buf.length} (header total ${o.total}) sections`, o.secs.map(s => `${s.off}+${s.size}`).join(' '));
  console.log('files:', [...new Set(o.names)].join(' '));
  console.log(`S4: N=${o.N} parsed entries=${o.entries.length} parts=${o.entries.reduce((a, e) => a + e.count, 0)} exact=${o.s4exact}`);
  console.log(`S3 sheets=${o.sheets.length} S5 anims=${o.anims.length} exact=${o.s5exact}`);
  o.entries.slice(0, 5).forEach((e, i) => console.log(i, JSON.stringify(e.parts)));
}

// JSON export: node opdinfo.mjs file.opd --json > out.json   (see docs/SPRITES.md)
