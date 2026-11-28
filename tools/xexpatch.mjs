// Apply an XEX2 delta patch (title update default.xexp / dll*.dllp, header key 0x5FF) to its base XEX2.
// Port of Xenia XexModule::ApplyPatch + lzxdelta_apply_patch (docs/EXTRACTION.md).
// Usage: node tools/xexpatch.mjs <base.xex> <patch.xexp> <out.xex> [out.pe]
//   out.xex: patched XEX2, unencrypted, "basic" compression (Ghidra XEXLoaderWV / xex_extract.mjs load it; signature not valid)
//   out.pe : patched raw PE image (load address unchanged)
import fs from 'node:fs'; import crypto from 'node:crypto';
import { Lzx } from './lzx.mjs';
import { RETAIL_KEY, aesEcbDec, aesCbcDec, xexOpts, xexImage, xexVersion } from './xex_extract.mjs';

const [basePath, patchPath, outXex, outPe] = process.argv.slice(2);
if (!outXex) { console.error('usage: xexpatch.mjs <base.xex> <patch.xexp> <out.xex> [out.pe]'); process.exit(1); }
const base = fs.readFileSync(basePath), pat = fs.readFileSync(patchPath);
const sha1 = (b) => crypto.createHash('sha1').update(b).digest();

// delta record list: {old_addr, new_addr, u16 uncompressed_len, u16 compressed_len, data}; 0 = zero fill, 1 = copy old->new, else LZX with old bytes as window
function applyDelta(src, start, len, win, dest) {
  const end = start + len;
  for (let p = start; p + 12 <= end;) {
    const oldA = src.readUInt32BE(p), newA = src.readUInt32BE(p + 4), ulen = src.readUInt16BE(p + 8), clen = src.readUInt16BE(p + 10);
    if (!oldA && !newA && !ulen && !clen) break;
    if (clen === 0) dest.fill(0, newA, newA + ulen);
    else if (clen === 1) dest.copy(dest, newA, oldA, oldA + ulen);
    else {
      const buf = Buffer.alloc(win + ulen); // window: zeros, then the old bytes at its end; output follows
      dest.copy(buf, win - ulen, oldA, oldA + ulen);
      new Lzx(Math.log2(win)).stream(src.subarray(p + 12, p + 12 + clen), buf, win, ulen);
      buf.copy(dest, newA, win, win + ulen);
    }
    p += 12 + (clen > 1 ? clen : 0);
  }
}

const popt = xexOpts(pat), d = popt[0x5ff], ff = popt[0x3ff];
if (d === undefined) throw new Error('no delta patch descriptor (0x5FF): not a patch');
const D = (o) => pat.readUInt32BE(d + o);
const targetVer = D(4), sourceVer = D(8), digestSrc = pat.slice(d + 0xc, d + 0x20), imageKeySrc = pat.slice(d + 0x20, d + 0x30);
const sizeTargetHdr = D(0x30), hSrcOff = D(0x34), hSrcSize = D(0x38), hTgtOff = D(0x3c);
const iSrcOff = D(0x40), iSrcSize = D(0x44), iTgtOff = D(0x48);
const win = pat.readUInt32BE(ff + 8), pEnc = pat.readUInt16BE(ff + 4), pComp = pat.readUInt16BE(ff + 6);
if (pComp !== 3) throw new Error('patch compression ' + pComp + ' (expected 3 = delta)');
console.log(`patch ${xexVersion(sourceVer)} -> ${xexVersion(targetVer)}, window 0x${win.toString(16)}`);

// base
const B = xexImage(base); const baseHs = base.readUInt32BE(8);
const bsec = base.readUInt32BE(16);
if (!sha1(base.slice(bsec + 8, bsec + 0x108)).equals(digestSrc)) console.warn('WARN base RSA signature hash != patch digest_source (wrong base?)');

// 1. header
const hdrTarget = sizeTargetHdr || hTgtOff + hSrcSize;
const hdr = Buffer.alloc(Math.max(hdrTarget, baseHs)); base.copy(hdr, 0, 0, baseHs);
if (hSrcOff) hdr.copy(hdr, hTgtOff, hSrcOff, hSrcOff + hSrcSize);
if (hdrTarget < hdr.length) hdr.fill(0, hdrTarget);
applyDelta(pat, d + 0x4c, pat.readUInt16BE(d + 0x4c + 10) + 12, win, hdr);
const H = hdr.slice(0, hdrTarget);
if (H.slice(0, 4).toString() !== 'XEX2') throw new Error('patched header is not XEX2');

// 2. keys: new base key from patched header, patch key = AES(newBaseKey, patch aes_key); image_key_source must give the old key
const hsec = H.readUInt32BE(16);
const newBaseKey = aesEcbDec(RETAIL_KEY, H.slice(hsec + 0x150, hsec + 0x160));
const psec = pat.readUInt32BE(16);
const patchKey = aesEcbDec(newBaseKey, pat.slice(psec + 0x150, psec + 0x160));
if (!aesEcbDec(newBaseKey, imageKeySrc).equals(B.sessionKey)) throw new Error('patch image key does not match base XEX');

// 3. image
const newImageSize = H.readUInt32BE(hsec + 4);
const img = Buffer.alloc(Math.max(B.imageSize, newImageSize)); B.img.copy(img, 0, 0, B.imageSize);
if (iSrcOff) img.copy(img, iTgtOff, iSrcOff, iSrcOff + iSrcSize);
const imgTarget = iTgtOff + iSrcSize;
if (imgTarget < B.imageSize) img.fill(0, imgTarget, B.imageSize);
const pHs = pat.readUInt32BE(8);
let pdata = pat.slice(pHs); pdata = pdata.slice(0, pdata.length & ~15);
if (pEnc === 1) pdata = aesCbcDec(patchKey, pdata);
let bsize = pat.readUInt32BE(ff + 12), bhash = pat.slice(ff + 16, ff + 36), p = 0, nblk = 0;
while (bsize) {
  const blk = pdata.subarray(p, p + bsize);
  if (!sha1(blk).equals(bhash)) throw new Error(`patch block ${nblk} hash mismatch (wrong key?)`);
  const nsize = blk.readUInt32BE(0), nhash = blk.slice(4, 24);
  applyDelta(pdata, p + 24, bsize - 24, win, img);
  p += bsize; bsize = nsize; bhash = nhash; nblk++;
}
const pe = img.slice(0, newImageSize);
// verify against the signed page hash chain of the patched header: digest in descriptor i-1 (section_digest for i=0) = SHA1(region i + descriptor i)
{
  const pageSize = H.readUInt32BE(hsec + 0x10c) & 0x10000000 ? 0x1000 : 0x10000, n = H.readUInt32BE(hsec + 0x180);
  const desc = (i) => H.slice(hsec + 0x184 + i * 24, hsec + 0x19c + i * 24); let o = 0;
  for (let i = 0; i < n; i++) {
    const size = (desc(i).readUInt32BE(0) >>> 4) * pageSize;
    const want = i ? desc(i - 1).slice(4) : H.slice(hsec + 0x114, hsec + 0x128);
    if (!sha1(Buffer.concat([pe.slice(o, o + size), desc(i)])).equals(want)) throw new Error(`page hash mismatch at image offset 0x${o.toString(16)}`);
    o += size;
  }
  console.log(`page hashes OK (${n} regions, 0x${o.toString(16)} bytes)`);
}
console.log(`image 0x${B.imageSize.toString(16)} -> 0x${newImageSize.toString(16)}, ${nblk} blocks, head ${pe.slice(0, 2).toString('latin1')}`);

// 4. write: patched header with file format info rewritten to (no encryption, basic compression, one block), then the image
const out = Buffer.from(H); const hs = out.readUInt32BE(8); const oopt = xexOpts(out); const off = oopt[0x3ff];
if (out.readUInt32BE(off) < 16) throw new Error('file format info too small');
out.writeUInt32BE(16, off); out.writeUInt16BE(0, off + 4); out.writeUInt16BE(1, off + 6);
out.writeUInt32BE(newImageSize, off + 8); out.writeUInt32BE(0, off + 12);
out.writeUInt32BE(out.readUInt32BE(4) & ~0x70, 4); // clear patch flags in module flags (base had none)
const xex = Buffer.alloc(hs + newImageSize); out.copy(xex, 0, 0, Math.min(out.length, hs)); pe.copy(xex, hs);
fs.writeFileSync(outXex, xex);
if (outPe) fs.writeFileSync(outPe, pe);
const ex = oopt[0x40006];
console.log(`wrote ${outXex}${outPe ? ' + ' + outPe : ''}; header version ${ex !== undefined ? xexVersion(out.readUInt32BE(ex + 4)) : '?'}`);
