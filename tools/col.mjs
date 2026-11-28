// .col = colour palette bank. Layout (docs/SPRITES.md): 0x20 header (byte 0x1f = channel format), then 4096 x 4-byte entries [B,G,R,A] (D3DCOLOR byte order).
//   format byte 0x1f == 2 : channels 0..31  (5 bit)            -> expand (v<<3)|(v>>2)
//   format byte 0x1f == 1  : channels 0..63 (6 bit; odd values occur) -> v>>1 then expand (keeps 5 of the 6 bits)
//   format byte 0x1f == 0  : channels 0..255 (8 bit, used as is): only c_succ.col (Yorick, bone greys 0x18..0xd0) and c_chand0.col;
//                            read as 5/6 bit they saturated to white / cyan / yellow (V 2026-10-30: "colors are weird" on Yorick)
// 16-colour palette p = entries [16p .. 16p+15] (256 palettes). Entry 0 of a palette = transparent (renderer ignores it).
// An 8bpp sheet uses entries [pal*16 + v] contiguous (v = 0..255). Byte A: usually 0, small values (<=15) in some files, meaning unknown; ignored.
import fs from 'fs';
const e8 = v => (v << 3) | (v >> 2);
export function parseCol(buf) {
  const fmt = buf[0x1f], sh = fmt === 2 ? 0 : 1, ent = new Array(4096);
  const ch = v => fmt === 0 ? v : e8(Math.min(31, v >> sh));
  for (let i = 0; i < 4096; i++) { const o = 0x20 + 4*i; ent[i] = [ch(buf[o+2]), ch(buf[o+1]), ch(buf[o]), 255]; }
  return { entries: ent, color: (pal, v) => ent[(pal * 16 + v) % 4096] };
}
export const loadCol = f => parseCol(fs.readFileSync(f));
