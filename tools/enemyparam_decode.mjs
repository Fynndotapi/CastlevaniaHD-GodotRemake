// EnemyParam_named.json -> EnemyParam_decoded.json with named columns (docs/COMBAT.md "EnemyParam record").
// usage: node enemyparam_decode.mjs <assets/json dir>
import fs from 'node:fs';
import path from 'node:path';
const dir = process.argv[2] || 'assets/json';
const src = JSON.parse(fs.readFileSync(path.join(dir, 'EnemyParam_named.json'), 'utf8'));
// item id category base table at 0x821d4878 (patched exe): id = BASE[hi u16] + lo u16
const BASE = [0, 1, 41, 51, 551, 1551, 1651, 1851, 1861, 2061, 2161, 2211, 2221, 2321, 7321, 8321, 8331];
const u16 = v => v & 0xffff;
const u32 = (h, l) => ((u16(h) << 16) | u16(l)) >>> 0;
const s32 = (h, l) => u32(h, l) | 0;
const itemId = v => v === 0xffffffff ? -1 : (BASE[v >>> 16] ?? 0) + (v & 0xffff);
const out = src.records.map(r => {
  const item = u32(r.o1c, r.o1e), rare = u32(r.o20, r.o22), soul = u32(r.o24, r.o26);
  return {
    index: r.index, name: r.name, display_name: r.display_name,
    bestiary_picture: u32(r.o00, r.o02),           // rec@0 (code)
    hp: s32(r.o04, r.o06),                         // rec@4 -> max HP x F[0] x hpScale
    stat_08: s32(r.o08, r.o0a),                    // rec@8 -> enemy+0xa0/+0xa4 (unscaled, use unknown)
    atk: s32(r.o0c, r.o0e),                        // rec@12 -> enemy+0xa8 (INFERRED ATK)
    def: s32(r.o10, r.o12),                        // rec@16 -> enemy+0xb0
    stat_14: s32(r.o14, r.o16),                    // rec@20 -> enemy+0xb8 float (unknown)
    exp: u32(r.o18, r.o1a),                        // rec@0x18 reward points (INFERRED EXP/score)
    drop_item_raw: item, drop_item_id: itemId(item), drop_rate_permille: u16(r.o46),
    rare_item_raw: rare, rare_item_id: itemId(rare), rare_rate_permille: u16(r.o48),
    soul_raw: soul, soul_cat_o24: u16(r.o24), soul_id: u16(r.o26) + 0x673, soul_rate_permille: u16(r.o2c),
    stat_2c: u16(r.o2c) /* same field as soul_rate */, u16_2a: r.o2a, u16_2e: r.o2e,
    // resist[0..10] (s16 @0x30..0x44) copied to enemy+0xc4 and passed to Damage(); elements 0..7, then 3 ailments
    resist: [r.o30, r.o32, r.o34, r.o36, r.o38, r.o3a, r.o3c, r.o3e, r.o40, r.o42, r.o44],
    u16_4a: r.o4a, bestiary_flag: r.o4c, u16_4e: r.o4e,
  };
});
fs.writeFileSync(path.join(dir, 'EnemyParam_decoded.json'), JSON.stringify({ itemBase: BASE, records: out }, null, 1));
console.log('EnemyParam_decoded.json', out.length);
