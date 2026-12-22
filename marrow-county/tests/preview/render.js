// node render.js SNAP.json OUT.png [cols=4] [w=480] [h=270] [every=1] [video=OUT.mp4 fps=20] [opt={json}] [shot={json}] [keep=DIR]
const http = require('http'), fs = require('fs'), path = require('path'), { execFileSync } = require('child_process');
const { chromium } = require('playwright');
const [snap, out, ...rest] = process.argv.slice(2);
const a = Object.fromEntries(rest.map(s => { const i = s.indexOf('='); return [s.slice(0, i), s.slice(i + 1)]; }));
const W = +(a.w || 480), H = +(a.h || 270), cols = +(a.cols || 4), every = +(a.every || 1);
const BUILD = process.env.MARROW_BUILD || path.join(__dirname, '../../build'), THREE = process.env.THREE_DIR || path.join(__dirname, 'node_modules/three');
const types = { '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json', '.glb': 'model/gltf-binary' };
const srv = http.createServer((q, s) => {
  const u = decodeURIComponent(q.url.split('?')[0]);
  const f = u === '/' ? path.join(__dirname, 'page.html') : u === '/snap.json' ? path.resolve(snap) : u.startsWith('/fonts/') ? path.join(THREE, '../@fontsource', path.normalize(u.slice(7))) : u.startsWith('/three/') ? path.join(THREE, path.normalize(u.slice(7))) : u.startsWith('/build/') ? path.join(BUILD, path.normalize(u.slice(7))) : null;
  if (!f || !fs.existsSync(f)) { s.writeHead(404); return s.end(); }
  s.writeHead(200, { 'content-type': types[path.extname(f)] || 'application/octet-stream' });
  q.method === 'HEAD' ? s.end() : fs.createReadStream(f).pipe(s);
}).listen(0, async () => {
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const p = await b.newPage({ viewport: { width: W, height: H } });
  p.on('pageerror', e => console.log('page error', e.message)); p.on('console', m => m.type() === 'error' && !/404/.test(m.text()) && console.log('console', m.text()));
  await p.goto(`http://127.0.0.1:${srv.address().port}/`); await p.waitForFunction('window.ready');
  const opt = Object.assign({ w: W, h: H }, a.opt ? JSON.parse(a.opt) : {}), shot = a.shot ? JSON.parse(a.shot) : {};
  const info = await p.evaluate(o => window.load('/snap.json', o), opt);
  if (info.missing.length) console.log('missing meshes:', info.missing.join(' '));
  const dir = fs.mkdtempSync(path.join(require('os').tmpdir(), 'shots-')); const files = []; let tris = 0;
  for (let k = 0; k < info.frames; k += every) {
    const [t, url] = await p.evaluate(([k, s]) => { const t = window.shot(k, s); return [t, document.querySelector('canvas').toDataURL('image/jpeg', .9)]; }, [k, shot]);
    tris = Math.max(tris, t); const f = path.join(dir, String(files.length).padStart(4, '0') + '.jpg'); fs.writeFileSync(f, Buffer.from(url.split(',')[1], 'base64')); files.push([f, info.notes[k]]);
  }
  await b.close(); srv.close();
  if (a.keep) { fs.rmSync(a.keep, { recursive: true, force: true }); fs.mkdirSync(a.keep, { recursive: true }); files.forEach(([f]) => fs.copyFileSync(f, path.join(a.keep, path.basename(f)))); }
  if (a.video) execFileSync(process.env.FFMPEG || 'ffmpeg', ['-y', '-loglevel', 'error', '-framerate', a.fps || '20', '-i', path.join(dir, '%04d.jpg'), '-pix_fmt', 'yuv420p', '-crf', '22', a.video]);
  if (out !== '-') execFileSync(process.env.PY || 'python3', ['-c', `
import sys, json
from PIL import Image, ImageDraw
fs = json.loads(sys.argv[1]); cols = int(sys.argv[2]); W, H = int(sys.argv[3]), int(sys.argv[4])
n = len(fs); cols = min(cols, n); rows = (n + cols - 1) // cols
o = Image.new('RGB', (cols * W, rows * H))
for i, (f, t) in enumerate(fs):
    im = Image.open(f); d = ImageDraw.Draw(im)
    if t: d.text((6, 4), t, fill=(255, 240, 120))
    o.paste(im, (i % cols * W, i // cols * H))
o.save(sys.argv[5], quality=88)`, JSON.stringify(files), String(cols), String(W), String(H), out]);
  fs.rmSync(dir, { recursive: true });
  console.log(`${files.length} frames, up to ${Math.round(tris / 1000)}k triangles`);
});
