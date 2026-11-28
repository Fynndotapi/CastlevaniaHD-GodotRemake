// Stage -> BGM cue table of default.xex (docs/AUDIO.md "Stage BGM").
// usage: node tools/stagebgm.mjs <default.pe> <out.json>   (PE from xex_extract.mjs)
// Stage record (0x98 bytes, patched exe .rdata from 0x821040f8): name[16] "stageNN_MM", map[16] "mapNN_MM", 6 x u32 (index, flags, ...),
// words 2 / 3 (+0x28 / +0x2c) = the boss-room marker point on the lobby map picture (emitted as `marker`), bgm[32] = stage cue, bossBgm[32] = boss-fight cue, extra[32] (+0x78) = third cue (sel 1; only 00_08 sets it, BGM_3_B3).
import fs from 'fs';
const [pe, out] = process.argv.slice(2);
const d = fs.readFileSync(pe);
const str = (o, n) => { let e = o; while (e < o + n && d[e]) e++; return d.toString('latin1', o, e); };
const res = {};
let o = 0;
while ((o = d.indexOf('stage', o)) >= 0) {
  const nm = str(o, 16);
  if (/^stage\d\d_\d\d$/.test(nm) && str(o + 16, 16) === 'map' + nm.slice(5)) {
    res[nm.slice(5)] = { bgm: str(o + 0x38, 32), boss: str(o + 0x58, 32), marker: [d.readUInt32BE(o + 0x28), d.readUInt32BE(o + 0x2c)], fail_jingle: d.readUInt32BE(o + 0x30), success_alt: d.readUInt32BE(o + 0x34) };   // words 4 / 5: Failed jingle BGM_008 + v (v 1..4, > 4 -> 0), word 5 == 1 -> Success jingle BGM_006 (INFERRED source, docs/menus/game-over.md)   // u32 words 2 / 3 = boss-room marker point on the 512 x 400 map picture (stages/00_00.md step 11)
    const ex = str(o + 0x78, 32); if (ex) res[nm.slice(5)].extra = ex;   // third cue: sound manager slot +0x30 (sel 1), e.g. 00_08 BGM_3_B3
    o += 0x98;
  } else o++;
}
fs.writeFileSync(out, JSON.stringify(res, null, 1) + '\n');
console.log(Object.entries(res).map(([k, v]) => `${k}: ${v.bgm} / ${v.boss}`).join('\n'));
