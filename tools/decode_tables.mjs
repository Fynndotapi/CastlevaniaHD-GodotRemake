// Decode data/player/*set.dat, data/enemy/EnemyParam.dat, player_default.def to JSON.
// Usage: node tools/decode_tables.mjs <extracted data dir> <out dir>
// Tables share a header: char[4] magic, u32 version, u32 count, u32 0, u32 0 (20 bytes, big-endian),
// then count fixed-size records. EnemyParam.dat has a 12-byte header (magic, version, count).
// Field semantics are mostly unknown: columns are exported as raw s16 named by byte offset ("oXX").
import fs from 'node:fs'; import path from 'node:path';
const [dataDir, outDir] = process.argv.slice(2);
if (!dataDir || !outDir) { console.error('usage: decode_tables.mjs <data dir> <out dir>'); process.exit(1); }
fs.mkdirSync(outDir, { recursive: true });
const hex = n => n.toString(16).padStart(2, '0');
// file -> record size (derived: (filesize-20)/count)
const TABLES = {
  'weaponset.dat': 150, 'guardset.dat': 78, 'soulset.dat': 60, 'useset.dat': 58, 'subweaponset.dat': 70,
  'unionset.dat': 36, 'spiritset.dat': 62, 'learningset.dat': 58, 'martialartsset.dat': 60, 'specialset.dat': 54,
  'weaponskillset.dat': 54, 'personalskillset.dat': 12, 'beast4set.dat': 62, 'darkmagicset.dat': 62, 'glyphset.dat': 62,
};
function rec(b, base, size, named) {
  const o = {};
  if (named) { o.id = b.readUInt32BE(base); o.text_id = b.readUInt32BE(base + 4); }
  for (let i = named ? 8 : 0; i < size; i += 2) o['o' + hex(i)] = b.readInt16BE(base + i);
  return o;
}
for (const [f, size] of Object.entries(TABLES)) {
  const b = fs.readFileSync(path.join(dataDir, 'player', f));
  const count = b.readUInt32BE(8);
  if (20 + count * size !== b.length) throw new Error(f + ' size mismatch');
  const named = !['weaponset.dat', 'subweaponset.dat', 'personalskillset.dat'].includes(f);
  const out = { magic: b.slice(0, 4).toString(), version: b.readUInt32BE(4), recordSize: size, records: [] };
  for (let r = 0; r < count; r++) out.records.push(rec(b, 20 + r * size, size, named));
  fs.writeFileSync(path.join(outDir, f.replace('.dat', '.json')), JSON.stringify(out));
  console.log(f, count, 'x', size);
}
// EnemyParam.dat: 12-byte header, 53 x 96-byte records; last 16 bytes of each record = name.
{
  const b = fs.readFileSync(path.join(dataDir, 'enemy', 'EnemyParam.dat'));
  const count = b.readUInt32BE(8); const out = { magic: 'ENEM', version: b.readUInt32BE(4), recordSize: 96, records: [] };
  for (let r = 0; r < count; r++) {
    const base = 12 + r * 96; const o = { index: r, name: b.slice(base + 80, base + 96).toString('latin1').replace(/\0.*/s, '') };
    for (let i = 0; i < 80; i += 2) o['o' + hex(i)] = b.readInt16BE(base + i);
    out.records.push(o);
  }
  fs.writeFileSync(path.join(outDir, 'EnemyParam.json'), JSON.stringify(out)); console.log('EnemyParam', count);
}
// player_default.def: u32 count, then variable-length records; parsed heuristically: name16 + path16 + u32 id list
{
  const b = fs.readFileSync(path.join(dataDir, 'player', 'player_default.def'));
  const count = b.readUInt32BE(0); const chars = [];
  const names = [];
  for (let i = 8; i < b.length - 32; i++) {
    if (b[i] >= 0x41 && b[i] <= 0x5a && (i === 0 || b[i - 1] === 0) && /^[A-Za-z]/.test(b.slice(i, i + 4).toString('latin1'))
      && /^[A-Za-z]+\0/.test(b.slice(i, i + 16).toString('latin1')) && /^[a-z_]+\/[a-z_0-9]+\0/.test(b.slice(i + 16, i + 32).toString('latin1'))) names.push(i);
  }
  for (let k = 0; k < names.length; k++) {
    const p = names[k]; const s = x => b.slice(x, x + 16).toString('latin1').replace(/\0.*/s, '');
    const n = b[p + 33]; const kind = b[p + 32]; const ids = [];
    for (let j = 0; j < n; j++) ids.push(b.readUInt32BE(p + 36 + j * 4));
    const end = k + 1 < names.length ? names[k + 1] : b.length;
    chars.push({ name: s(p), folder: s(p + 16), kind, idCount: n, ids, offset: p, rawEnd: end });
  }
  fs.writeFileSync(path.join(outDir, 'player_default.json'), JSON.stringify({ count, chars }, null, 1)); console.log('player_default', chars.length, 'chars');
}
