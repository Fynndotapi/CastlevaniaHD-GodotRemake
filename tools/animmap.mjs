// DLL anim id -> OPD anim index tables of the player DLLs (docs/CHARACTERS.md "Anim id map", roadmap M2/03).
// Each player DLL holds 268 entries {u32 opd anim (255 = none), u32 mode} (mode 2 on looping anims, INFERRED);
// Soma's table is copied to the host by vt+0x264 (0x830a12a8) and read by 0x8244a250 (ATTACK_AND_CANDLES.md 1c).
// Usage: node tools/animmap.mjs <data/player_dll dir> <out.json>
import fs from 'node:fs'; import path from 'node:path';
import { xexImage } from './xex_extract.mjs';

// patched 0.0.2.4 DLLs: table address, baked sprite folder (godot/assets/...), OPD anim count
const TABLES = {
  Soma: [0x830922e0, 'soma', 104],
  Alucard: [0x83002260, 'players/aru_00', 86],
  Jonathan: [0x83122298, 'players/tpm', 83],
  Charlotte: [0x831b2390, 'players/tpf', 53],
  Shanoa: [0x83242230, 'players/rplay', 118],
};
const N = 268;

const [dir, out] = process.argv.slice(2);
if (!dir || !out) { console.error('usage: node tools/animmap.mjs <player_dll dir> <out.json>'); process.exit(1); }
const res = {};
for (const [c, [addr, sprite, count]] of Object.entries(TABLES)) {
  const { img, loadAddr } = xexImage(fs.readFileSync(path.join(dir, `dll${c}.dll`)));
  const o = addr - loadAddr, map = [];
  for (let i = 0; i < N; i++) {
    const a = img.readUInt32BE(o + i * 8), m = img.readUInt32BE(o + i * 8 + 4);
    if (!((a < count || a === 255) && m <= 3)) throw new Error(`${c}: entry ${i} (${a}, ${m}) out of range, table moved?`);
    map.push(a === 255 ? null : [a, m]);
  }
  res[c] = { dll: `dll${c}.dll`, table: '0x' + addr.toString(16), sprite, map };
}
fs.mkdirSync(path.dirname(out), { recursive: true });
fs.writeFileSync(out, JSON.stringify(res));
console.log('animmap:', Object.entries(res).map(([c, v]) => `${c} ${v.map.filter(Boolean).length}`).join(', '), '->', out);
