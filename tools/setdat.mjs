// Decode data/stage/*_set.dat ("SSD*", big-endian) -> JSON. Layout and confidence: docs/STAGES.md "set.dat".
// Loader in default.xex 0.0.2.4: 0x82594d80 (zones, enemies, objects). All x/y are stage pixels (= .hit2 cell * 16).
// Usage: node setdat.mjs IN.dat OUT.json   |   node setdat.mjs --dir STAGEDIR OUTDIR
import fs from 'fs';
import path from 'path';

const cstr = (b, o, n) => { const e = b.indexOf(0, o); return b.toString('latin1', o, e < 0 || e > o + n ? o + n : e); };
const hex = (b, o, n) => b.toString('hex', o, o + n);
// u16 with 2 mode bits on top and a 14-bit signed value (bit 0x2000 = sign), as the loader decodes it.
const modeVal = w => ({ mode: w >> 14, v: (w & 0x2000) ? (w & 0x3fff) - 0x4000 : w & 0x3fff });

// Per-class param names from each class's init (vtable+0x48), patched exe. Snap: 82377178 = floor search down 0x40 px,
// 82377208 = ceiling search up 0x40 px. Meanings beyond the stored field are INFERRED (docs/STAGES.md).
const s32 = v => v | 0, f32 = v => new Float32Array(new Uint32Array([v]).buffer)[0];
const NAMED = {
  candle: (p, n) => ({ snap: ['none', 'ceiling', 'floor'][p[0] < 3 ? p[0] : 0], variant: p[1], ...(n > 8 && { p2: p[2] }) }),
  bossDoor: p => ({ snap: p[0] === 1 ? 'ceiling' : 'floor', p1: f32(p[1]) }),
  footSwitch: p => ({ p0: !!p[0], p1: !!p[1] }),
  switch: p => ({ p0: !!p[0], p1: !!p[1], p2: !!p[2], w: s32(p[3]), h: s32(p[4]) }),
  treasureBox: p => ({ type: p[0], p1: !!p[1], p2: s32(p[2]), p3: s32(p[3]),
    pairs: Array.from({ length: (p.length - 4) >> 1 }, (_, i) => [p[4 + 2 * i], p[5 + 2 * i]]) }),
  elevator: p => ({ type: p[0] < 3 ? p[0] : 2 }),
  warpMirror: p => ({ toX: s32(p[0]), toY: s32(p[1]), type: p[2] < 4 ? p[2] : 3 }),
  moveFloor: p => ({ type: p[0] < 6 ? p[0] : 0, p1: !!p[1], p2: !!p[2], speed: Math.abs(s32(p[3])), reverse: s32(p[3]) < 0, p4zero: !p[4],
    path: Array.from({ length: (p.length - 5) >> 1 }, (_, i) => [s32(p[5 + 2 * i]), s32(p[6 + 2 * i])]) }),
};
NAMED.moveFloor2 = NAMED.moveFloor;

export function parseSetDat(b) {
  if (b.toString('latin1', 0, 4) !== 'SSD*') throw new Error('not SSD*');
  const offSpawn = b.readUInt32BE(4), offZone = b.readUInt32BE(8), offEnemy = b.readUInt32BE(12);
  const offObj = b.readUInt32BE(16), objBytes = b.readUInt32BE(20);
  const nSpawn = b.readUInt16BE(24), nZone = b.readUInt16BE(26), nEnemy = b.readUInt16BE(28);
  const offSpawnF = b.readUInt32BE(32);
  const head = { offSpawn, offZone, offEnemy, offObj, objBytes, nSpawn, nZone, nEnemy, u1e: b.readUInt16BE(30), offSpawnF };

  // Player start points, read at 0x8245ca74: point[playerSlot % count], x = raw>>1, flag = raw&1.
  const spawns = [];
  for (let i = 0; i < nSpawn; i++) {
    const rx = b.readInt16BE(offSpawn + 4 * i);
    spawns.push({ x: rx >> 1, y: b.readInt16BE(offSpawn + 4 * i + 2), flip: rx & 1 });
  }
  const spawnFloats = [];
  for (let o = offSpawnF; o < offZone; o += 4) spawnFloats.push(b.readFloatBE(o));
  // 0x825928d0(i): enemy stat multipliers, [0..2] normal enemies, [3..5] enemies with obj+0xec set (INFERRED boss).
  const statScale = { normal: spawnFloats.slice(0, 3), boss: spawnFloats.slice(3, 6) };

  // Zones (40 B): 0x8224c8b8(name, rect, b9, b8, b10 != 0, u32@12); init 0x822498e8: b9 = enemies created
  // up front (pool), b8 = total spawn limit (0 = none), b10 -> zone+0xb2, u32@12 = param passed to each enemy (as enemy.param).
  const zones = [];
  for (let i = 0; i < nZone; i++) {
    const o = offZone + 40 * i, y0 = modeVal(b.readUInt16BE(o + 2));
    zones.push({ x0: b.readInt16BE(o), y0: y0.v, x1: b.readInt16BE(o + 4), y1: b.readInt16BE(o + 6), mode: y0.mode,
      pool: b[o + 9], spawnLimit: b[o + 8], b10: b[o + 10], enemyParam: b.readUInt32BE(o + 12), b11: b[o + 11],
      name: cstr(b, o + 16, 16), tail: hex(b, o + 32, 8) });
  }

  // Enemies (32 B): 0x8224c478(name, x = raw>>1, y, raw&1, u32@0, 0); flag -> facing vector obj+0x78, param -> enemy vtable+0x4c.
  const enemies = [];
  for (let i = 0; i < nEnemy; i++) {
    const o = offEnemy + 32 * i, rx = b.readInt16BE(o + 4), y = modeVal(b.readUInt16BE(o + 6));
    enemies.push({ name: cstr(b, o + 8, 16), x: rx >> 1, y: y.v, flip: rx & 1, mode: y.mode, param: b.readUInt32BE(o), tail: hex(b, o + 24, 8) });
  }

  // Objects (variable): u16 (mode<<14 | paramBytes), s16 x, s16 y, char name[26], params.
  // 0x82377770(name, x, y, params, paramBytes); leading '+' = child of the last object one level up.
  const objects = [], parents = [];
  for (let o = offObj; o + 32 <= offObj + objBytes;) {
    const w = b.readUInt16BE(o), len = w & 0x3fff;
    let name = cstr(b, o + 6, 26);
    const depth = name.match(/^\+*/)[0].length;
    name = name.slice(depth);
    if (!name) break; // alignment padding at the end
    const ob = { index: objects.length, name, x: b.readInt16BE(o + 2), y: b.readInt16BE(o + 4), mode: w >> 14, depth,
      parent: depth ? parents[depth - 1] ?? null : null, params: [] };
    for (let i = 0; i + 4 <= len; i += 4) ob.params.push(b.readUInt32BE(o + 32 + i));
    if (len & 3) ob.paramTail = hex(b, o + 32 + (len & ~3), len & 3);
    const f = NAMED[name]?.(ob.params, len);
    if (f) ob.fields = f;
    parents[depth] = ob.index; parents.length = depth + 1;
    objects.push(ob);
    o += 32 + len;
  }
  return { head, spawns, spawnFloats, statScale, zones, enemies, objects };
}

const args = process.argv.slice(2);
if (args[0] === '--dir') {
  fs.mkdirSync(args[2], { recursive: true });
  for (const f of fs.readdirSync(args[1]).filter(f => /_set(_hard)?\.dat$/.test(f)).sort()) {
    const j = parseSetDat(fs.readFileSync(path.join(args[1], f)));
    fs.writeFileSync(path.join(args[2], f.replace(/\.dat$/, '.json')), JSON.stringify(j, null, 1));
    console.log(f, `spawns ${j.spawns.length} zones ${j.zones.length} enemies ${j.enemies.length} objects ${j.objects.length}`);
  }
} else if (args.length === 2) {
  fs.writeFileSync(args[1], JSON.stringify(parseSetDat(fs.readFileSync(args[0])), null, 1));
} else console.log('usage: node setdat.mjs IN.dat OUT.json | --dir STAGEDIR OUTDIR');
