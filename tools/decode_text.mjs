// Decode data/text/textres_<lang>.txrc into JSON.
// Format (big-endian): "TXRC", u32 seed, u32 version(1), u32 hdrOff(0x20), u32 catOff(0x30), u32 idxOff(0x80), u32 dataOff,
// u32 0; at hdrOff: u16 categoryCount (+u16 0); at catOff: categoryCount x {u16 count, u16 firstIndex}; at idxOff: u32 per string
// (bits 31..22 = byte length, bits 21..0 = offset from dataOff). String bytes are obfuscated:
//   plain[j] = file[p] ^ ((int8(file[7]) * floor(p/3) + int8(file[4 + p%3])) & 0xff), with p = absolute file position.
// Usage: node tools/decode_text.mjs <extracted data dir> <out dir>
import fs from 'node:fs'; import path from 'node:path';
const [dataDir, outDir] = process.argv.slice(2);
fs.mkdirSync(outDir, { recursive: true });
const ENC = { ja: 'utf-8' };
for (const f of fs.readdirSync(path.join(dataDir, 'text')).filter(f => f.endsWith('.txrc'))) {
  const lang = f.match(/_(\w+)\.txrc/)[1]; const b = fs.readFileSync(path.join(dataDir, 'text', f));
  if (b.slice(0, 4).toString() !== 'TXRC') throw new Error('bad magic ' + f);
  const k = b.readInt8(7), catOff = b.readUInt32BE(0x10), idxOff = b.readUInt32BE(0x14), dataOff = b.readUInt32BE(0x18);
  const ncat = b.readUInt16BE(b.readUInt32BE(0x0c));
  const total = (dataOff - idxOff) / 4;
  const dec = new TextDecoder(ENC[lang] || 'utf-8');
  const str = i => { const w = b.readUInt32BE(idxOff + 4 * i), len = w >>> 22, off = (w & 0x3fffff) + dataOff; const o = Buffer.alloc(len);
    for (let j = 0; j < len; j++) { const p = off + j; o[j] = b[p] ^ ((k * Math.floor(p / 3) + b.readInt8(4 + (p % 3))) & 255); } return dec.decode(o); };
  const cats = [];
  for (let c = 0; c < ncat; c++) { const count = b.readUInt16BE(catOff + 4 * c), first = b.readUInt16BE(catOff + 4 * c + 2); cats.push({ first, count }); }
  const strings = []; for (let i = 0; i < total; i++) strings.push(str(i));
  fs.writeFileSync(path.join(outDir, `text_${lang}.json`), JSON.stringify({ lang, categories: cats, strings }));
  console.log(lang, 'cats', ncat, 'strings', total);
}
