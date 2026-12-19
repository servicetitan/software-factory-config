// Reproduces desktop/share/wallpaper.jpg from the Unsplash original (photo RYGq_PGtPPk by Dirk Lach):
// cover-crop to 2560x1440 (16:9), 24 px Gaussian blur, darkened to 66%, fine monochrome grain against JPEG banding.
// usage: node make-wallpaper.mjs <original.jpg> <out.jpg>   (needs playwright-core and Google Chrome)
import { chromium } from 'playwright-core';
import fs from 'node:fs';

const [input, output] = process.argv.slice(2);
const W = 2560, H = 1440, BLUR = 24, DARK = 0.66, NOISE = 5, QUALITY = 0.88;
const b = await chromium.launch({ channel: 'chrome' });
const page = await b.newPage();
const src = 'data:image/jpeg;base64,' + fs.readFileSync(input).toString('base64');
const b64 = await page.evaluate(async ({ src, W, H, BLUR, DARK, NOISE, QUALITY }) => {
  const img = new Image(); img.src = src; await img.decode();
  const c = document.createElement('canvas'); c.width = W; c.height = H; const x = c.getContext('2d');
  const s = Math.max(W / img.width, H / img.height);
  const dw = img.width * s, dh = img.height * s;
  const dx = (W - dw) / 2, dy = (H - dh) / 2;
  // overscan so the blur does not pull dark transparent edges in
  const pad = BLUR * 3;
  const t = document.createElement('canvas'); t.width = W + pad * 2; t.height = H + pad * 2;
  const tx = t.getContext('2d'); tx.clearRect(0, 0, t.width, t.height);
  tx.drawImage(img, dx, dy, dw + pad * 2, dh + pad * 2);
  x.filter = `blur(${BLUR}px) brightness(${DARK})`;
  x.drawImage(t, -pad, -pad);
  x.filter = 'none';
  const d = x.getImageData(0, 0, W, H), a = d.data; let seed = 12345;
  for (let i = 0; i < a.length; i += 4) {
    seed = (seed * 1664525 + 1013904223) >>> 0;
    const n = ((seed >>> 8) / 16777216 - 0.5) * NOISE; a[i] += n; a[i + 1] += n; a[i + 2] += n;
  }
  x.putImageData(d, 0, 0);
  return c.toDataURL('image/jpeg', QUALITY).split(',')[1];
}, { src, W, H, BLUR, DARK, NOISE, QUALITY });
fs.writeFileSync(output, Buffer.from(b64, 'base64'));
await b.close();
