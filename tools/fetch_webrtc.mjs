// Fetch the official godotengine/webrtc-native GDExtension into godot/addons/webrtc_native/ (docs/SETUP.md, roadmap M5/33 phase 1).
// Desktop builds need it for WebRTCPeerConnection / WebRTCMultiplayerPeer; the browser has WebRTC built in (the .gdextension excludes "web").
// Pinned version + sha256; the binaries stay out of git (.gitignore). Android / iOS / 32-bit libraries are skipped. Usage: node tools/fetch_webrtc.mjs [--force]
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import crypto from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const VERSION = '1.2.2-stable';
const URL_ZIP = `https://github.com/godotengine/webrtc-native/releases/download/${VERSION}/godot-extension-webrtc_native.zip`;
const SHA256 = '98e9446921740d995bd9ca1be48798dc3c2ceed51e044a25ce18b3cff11f56e5';
const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const dest = path.join(root, 'godot', 'addons', 'webrtc_native');

if (fs.existsSync(path.join(dest, 'webrtc_native.gdextension')) && !process.argv.includes('--force')) {
	console.log('webrtc_native already present (use --force to fetch again)');
	process.exit(0);
}
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'webrtc_dl-'));
try {
	console.log('downloading', URL_ZIP);
	const r = await fetch(URL_ZIP);
	if (!r.ok) throw new Error(`HTTP ${r.status}`);
	const buf = Buffer.from(await r.arrayBuffer());
	const sum = crypto.createHash('sha256').update(buf).digest('hex');
	if (sum !== SHA256) throw new Error(`sha256 mismatch: ${sum}`);
	const zip = path.join(tmp, 'ext.zip');
	fs.writeFileSync(zip, buf);
	const out = path.join(tmp, 'x');
	fs.mkdirSync(out);
	try { execFileSync('tar', ['-xf', 'ext.zip', '-C', 'x'], { cwd: tmp, stdio: 'ignore' }); } catch { execFileSync('unzip', ['-q', 'ext.zip', '-d', 'x'], { cwd: tmp }); }   // bsdtar (Windows 10+) or unzip; relative paths (GNU tar reads C: as a host)
	const src = path.join(out, 'addons', 'webrtc_native');
	fs.rmSync(dest, { recursive: true, force: true });
	fs.cpSync(src, dest, { recursive: true, filter: (p) => !/\.(android|ios|arm32|x86_32)\./.test(path.basename(p)) });
	console.log('installed', dest);
} finally {
	fs.rmSync(tmp, { recursive: true, force: true });
}
