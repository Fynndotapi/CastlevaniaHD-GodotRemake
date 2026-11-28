// Decrypt + decompress a retail XEX2 (AES-128-CBC, LZX "normal" or "basic" compression) into the raw PE image.
// Usage: node tools/xex_extract.mjs default.xex out.pe
import fs from 'node:fs'; import crypto from 'node:crypto'; import { fileURLToPath } from 'node:url'; import { Lzx } from './lzx.mjs';

export const RETAIL_KEY = Buffer.from('20B185A59D28FDC340583FBB0896BF91', 'hex');
export const aesEcbDec = (key, data) => { const d = crypto.createDecipheriv('aes-128-ecb', key, null); d.setAutoPadding(false); return Buffer.concat([d.update(data), d.final()]); };
export const aesCbcDec = (key, data) => { const d = crypto.createDecipheriv('aes-128-cbc', key, Buffer.alloc(16)); d.setAutoPadding(false); return Buffer.concat([d.update(data), d.final()]); };

// optional header table: key -> value (inline) or offset
export function xexOpts(b) {
  const opt = {}; const n = b.readUInt32BE(20);
  for (let i = 0; i < n; i++) opt[b.readUInt32BE(24 + i * 8)] = b.readUInt32BE(28 + i * 8);
  return opt;
}
// version word: major:4 minor:4 build:16 qfe:8
export const xexVersion = (v) => `${v >>> 28}.${(v >>> 24) & 15}.${(v >>> 8) & 0xffff}.${v & 255}`;

// b = whole XEX2 file; returns { img, sessionKey, imageSize, loadAddr, enc, comp }
export function xexImage(b) {
  if (b.slice(0, 4).toString() !== 'XEX2') throw new Error('not XEX2');
  const peOff = b.readUInt32BE(8), secOff = b.readUInt32BE(16), opt = xexOpts(b);
  const imageSize = b.readUInt32BE(secOff + 4), loadAddr = b.readUInt32BE(secOff + 0x110);
  const sessionKey = aesEcbDec(RETAIL_KEY, b.slice(secOff + 0x150, secOff + 0x160));
  const ff = opt[0x3ff]; const enc = b.readUInt16BE(ff + 4), comp = b.readUInt16BE(ff + 6);
  let data = b.slice(peOff); data = data.slice(0, data.length & ~15);
  if (enc === 1) data = aesCbcDec(sessionKey, data);
  let img;
  if (comp === 2) {
    const win = b.readUInt32BE(ff + 8); let bs = b.readUInt32BE(ff + 12);
    const lzx = new Lzx(Math.log2(win));
    img = Buffer.alloc(imageSize + 0x8000); let op = 0, p = 0;
    while (bs) {
      const next = data.readUInt32BE(p); const pnext = p + bs; p += 24;
      for (;;) { const cs = data.readUInt16BE(p); p += 2; if (!cs) break; const n = Math.min(0x8000, imageSize - op); lzx.frame(data.subarray(p, p + cs), img, op, n); op += n; p += cs; }
      p = pnext; bs = next;
    }
    img = img.slice(0, op);
  } else if (comp === 1) { // basic: (data_size, zero_size) blocks
    img = Buffer.alloc(imageSize); let op = 0, p = 0; const nb = (b.readUInt32BE(ff) - 8) / 8;
    for (let i = 0; i < nb; i++) { const ds = b.readUInt32BE(ff + 8 + i * 8), zs = b.readUInt32BE(ff + 12 + i * 8); data.copy(img, op, p, p + ds); p += ds; op += ds + zs; }
  } else if (comp === 0) img = data; else throw new Error('compression ' + comp + ' unsupported');
  return { img, sessionKey, imageSize, loadAddr, enc, comp, peOff, secOff, opt };
}

if (process.argv[1] && fileURLToPath(import.meta.url) === fs.realpathSync(process.argv[1])) {
  const [inp, outp] = process.argv.slice(2);
  const r = xexImage(fs.readFileSync(inp));
  console.log({ peOff: r.peOff.toString(16), imageSize: r.imageSize.toString(16), loadAddr: r.loadAddr.toString(16), enc: r.enc, comp: r.comp });
  fs.writeFileSync(outp, r.img); console.log('wrote', r.img.length, 'head', r.img.slice(0, 4).toString('latin1'));
}
