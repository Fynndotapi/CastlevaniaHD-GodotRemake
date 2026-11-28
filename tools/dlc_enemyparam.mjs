// DLC EnemyParamNN.dat (12-byte header, N x 96-byte records, name in the last 16 bytes: same format as the base EnemyParam.dat, docs/COMBAT.md
// "EnemyParam record") -> EnemyParam_dlcNN.json in the shape of EnemyParam_named.json (records[].name + oXX s16 columns).
// usage: node tools/dlc_enemyparam.mjs <EnemyParamNN.dat> <out dir>      (rebuild_assets.mjs step 5g)
import fs from 'node:fs'; import path from 'node:path';
const [inp, outDir] = process.argv.slice(2);
const b = fs.readFileSync(inp); const nn = /EnemyParam(\d+)\.dat$/i.exec(inp)?.[1] ?? 'xx';
const count = b.readUInt32BE(8); const out = { magic: b.toString('latin1', 0, 4), version: b.readUInt32BE(4), recordSize: 96, records: [] };
if (out.magic !== 'ENEM' || 12 + count * 96 !== b.length) throw new Error(inp + ': not an EnemyParam file');
for (let r = 0; r < count; r++) {
  const base = 12 + r * 96; const o = { index: r, name: b.toString('latin1', base + 80, base + 96).replace(/\0.*/s, '') };
  for (let i = 0; i < 80; i += 2) o['o' + i.toString(16).padStart(2, '0')] = b.readInt16BE(base + i);
  out.records.push(o);
}
fs.mkdirSync(outDir, { recursive: true });
fs.writeFileSync(path.join(outDir, `EnemyParam_dlc${nn}.json`), JSON.stringify(out)); console.log(`EnemyParam_dlc${nn}`, count);
