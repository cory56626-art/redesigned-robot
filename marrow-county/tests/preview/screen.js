// node screen.js SCREENS.json OUT.png [cols=2] [scale=1] [back=DIR]   draws what tests/screen.luau wrote down
const fs = require('fs'), path = require('path'), os = require('os'), { execFileSync } = require('child_process');
const { chromium } = require('playwright');
const [src, out, ...rest] = process.argv.slice(2);
const a = Object.fromEntries(rest.map(s => { const i = s.indexOf('='); return [s.slice(0, i), s.slice(i + 1)]; }));
const cols = +(a.cols || 2), scale = +(a.scale || 1), F = process.env.FONTS;
const shots = JSON.parse(fs.readFileSync(src));
const face = (fam, file, w) => `@font-face{font-family:"${fam}";font-weight:${w};src:url(data:font/woff2;base64,${fs.readFileSync(path.join(F, file)).toString('base64')})}`;
const css = F ? [face('HighwayGothic', 'overpass/files/overpass-latin-600-normal.woff2', 400), face('SpecialElite', 'special-elite/files/special-elite-latin-400-normal.woff2', 400),
  face('Merriweather', 'merriweather/files/merriweather-latin-700-normal.woff2', 700), face('PermanentMarker', 'permanent-marker/files/permanent-marker-latin-400-normal.woff2', 400)].join('\n') : '';
const IDS = JSON.parse(fs.readFileSync(path.join(__dirname, '../../assets/icons/ids.json')));
const PICS = { 122001617628953: 'lid', 136686340477174: 'red', ...Object.fromEntries(Object.entries(IDS).map(([k, v]) => [v, k])) }, pics = {};
for (const [id, f] of Object.entries(PICS)) { const p = path.join(process.env.MARROW_BUILD || 'build', 'foam', f + '.png'); if (fs.existsSync(p)) pics[id] = 'data:image/png;base64,' + fs.readFileSync(p).toString('base64'); }
const W = { Light: 300, Regular: 400, Medium: 500, Bold: 700 };
(async () => {
  const b = await chromium.launch(), dir = fs.mkdtempSync(path.join(os.tmpdir(), 'screens-')), files = [];
  for (const [i, s] of shots.entries()) {
    const p = await b.newPage({ viewport: { width: s.w, height: s.h }, deviceScaleFactor: scale });
    const back = a.back && fs.existsSync(path.join(a.back, String(i).padStart(4, '0') + '.jpg')) ? 'data:image/jpeg;base64,' + fs.readFileSync(path.join(a.back, String(i).padStart(4, '0') + '.jpg')).toString('base64') : null;
    await p.setContent(`<style>${css}*{box-sizing:border-box;margin:0}body{background:#333a3d;overflow:hidden}div{position:absolute}</style><body></body>`);
    const over = await p.evaluate(async ([s, back, W, pics]) => {
      if (back) document.body.style.background = `url(${back}) 0 0/100% 100%`;
      const rgba = (c, t) => `rgba(${c[0]},${c[1]},${c[2]},${Math.max(0, 1 - t)})`, notes = [];
      const later = [], im = {}, cuts = {};
      for (const k in pics) { im[k] = new Image(); im[k].src = pics[k]; await im[k].decode(); }
      // that much of the picture, in that colour
      const cut = n => { const k = [n.image, n.rect, n.ic].join(); if (cuts[k] || !im[n.image]) return cuts[k]; const m = im[n.image], r = n.rect || [0, 0, m.width, m.height], c = document.createElement('canvas'); c.width = r[2]; c.height = r[3]; const g = c.getContext('2d'); g.drawImage(m, ...r, 0, 0, r[2], r[3]);
        if (n.ic.some(v => v < 255)) { g.globalCompositeOperation = 'multiply'; g.fillStyle = `rgb(${n.ic})`; g.fillRect(0, 0, r[2], r[3]); g.globalCompositeOperation = 'destination-in'; g.drawImage(m, ...r, 0, 0, r[2], r[3]); } return cuts[k] = c.toDataURL(); };
      const put = (n, parent, inList) => {
        const d = document.createElement('div'); parent.appendChild(d); const S = d.style;
        S.width = `calc(${n.size[0] * 100}% + ${n.size[1]}px)`; S.height = `calc(${n.size[2] * 100}% + ${n.size[3]}px)`;
        if (inList) { S.position = 'relative'; S.flex = 'none'; } else { S.left = `calc(${n.pos[0] * 100}% + ${n.pos[1]}px)`; S.top = `calc(${n.pos[2] * 100}% + ${n.pos[3]}px)`; }
        S.transform = `translate(${inList ? 0 : -n.anchor[0] * 100}%,${inList ? 0 : -n.anchor[1] * 100}%) rotate(${n.rot}deg)` + (n.scale ? ` scale(${n.scale})` : '');
        S.transformOrigin = n.scale ? `${n.anchor[0] * 100}% ${n.anchor[1] * 100}%` : '50% 50%';
        S.zIndex = n.z; S.background = rgba(n.bg, n.bt); if (n.clip) S.overflow = 'hidden';
        if (n.image && cut(n)) { S.backgroundImage = `url(${cut(n)})`; S.backgroundSize = '100% 100%'; S.opacity = 1 - n.it; }
        if (n.corner) S.borderRadius = n.corner[0] ? `${n.corner[0] * 100}%` : `${n.corner[1]}px`;
        if (n.stroke) S.boxShadow = `0 0 0 ${n.stroke.w}px ${rgba(n.stroke.col, n.stroke.t)}`;
        if (n.grad) { const g = `linear-gradient(${n.grad.rot + 90}deg,${n.grad.s.map(([t, v]) => `rgba(0,0,0,${1 - v}) ${(t + (n.grad.off ? n.grad.off[0] : 0)) * 100}%`).join(',')})`; S.webkitMaskImage = g; if (n.grad.c.some(c => c[1] < 1)) S.background = `linear-gradient(${n.grad.rot + 90}deg,${n.grad.c.map(c => `${rgba([0, 1, 2].map(i => n.bg[i] * c[i + 1]), n.bt)} ${c[0] * 100}%`).join(',')})`; }
        if (n.list) { S.display = 'flex'; S.gap = n.list.pad + 'px'; S.flexDirection = n.list.dir === 'Horizontal' ? 'row' : 'column'; S.justifyContent = { Center: 'center', Left: 'flex-start', Right: 'flex-end' }[n.list.h]; }
        if (n.text) {
          const t = document.createElement('div'); d.appendChild(t); const T = t.style; t.textContent = n.text;
          T.fontFamily = n.font.split('/').pop().replace('.json', ''); T.fontWeight = W[n.weight] || 400; T.color = rgba(n.tc, n.tt); T.whiteSpace = n.wrap || n.scaled ? 'normal' : 'nowrap';
          if (n.st < 1) { const c = rgba(n.sc, n.st); T.textShadow = `1px 0 ${c},-1px 0 ${c},0 1px ${c},0 -1px ${c}`; }
          T.lineHeight = 1.25; T.textAlign = { Left: 'left', Right: 'right', Center: 'center' }[n.ax]; T.width = n.wrap || n.scaled ? '100%' : 'max-content';
          later.push([n, d, t]);
        }
        let into = d;
        if (n.off) { into = document.createElement('div'); d.appendChild(into); into.style.cssText = `left:0;top:${-n.off[1]}px;width:100%;height:100%`; }
        for (const k of Object.values(n.kids).sort((x, y) => x.order - y.order)) put(k, into, !!n.list);
      };
      for (const g of Object.values(s.guis).sort((x, y) => x.order - y.order)) {
        const d = document.createElement('div'); document.body.appendChild(d); d.style.cssText = `inset:0;z-index:${g.order};width:100%;height:100%;isolation:isolate`;
        for (const k of Object.values(g.kids)) put(k, d, false);
      }
      await document.fonts.ready;
      for (const [n, d, t] of later) {
        // Roblox's text size is the height of a line
        const set = v => t.style.fontSize = v * 0.8 + 'px'; let v = n.ts;
        if (n.scaled) { v = Math.min(n.max || 100, d.clientHeight); set(v); while (v > (n.min || 5) && (t.scrollHeight > d.clientHeight + 1 || t.scrollWidth > d.clientWidth + 1)) set(--v); } else set(v);
        const x = { Left: '0%', Center: '50%', Right: '100%' }[n.ax], y = { Top: '0%', Center: '50%', Bottom: '100%' }[n.ay];
        t.style.left = x; t.style.top = y; t.style.transform = `translate(-${x},-${y})`;
        const r = t.getBoundingClientRect(), q = d.getBoundingClientRect();
        if (n.tt < .9 && (r.height > q.height + 3 || r.width > q.width + 3)) notes.push(`"${n.text.slice(0, 60)}" is ${Math.round(r.width)}x${Math.round(r.height)} in ${Math.round(q.width)}x${Math.round(q.height)}`);
        if (n.tt < .9 && (r.left < -1 || r.top < -1 || r.right > innerWidth + 1 || r.bottom > innerHeight + 1)) notes.push(`"${n.text.slice(0, 60)}" is off the screen`);
      }
      return notes;
    }, [s, back, W, pics]);
    if (over.length) console.log(s.note + ':', over.join('; '));
    const f = path.join(dir, String(i).padStart(4, '0') + '.png'); await p.screenshot({ path: f }); await p.close(); files.push([f, s.note || '']);
  }
  await b.close();
  execFileSync(process.env.PY || 'python3', ['-c', `
import sys, json
from PIL import Image, ImageDraw
fs = json.loads(sys.argv[1]); cols = min(int(sys.argv[2]), len(fs))
ims = [Image.open(f).convert('RGB') for f, _ in fs]; W, H = ims[0].size
o = Image.new('RGB', (cols * (W + 6), (len(fs) + cols - 1) // cols * (H + 6)), (90, 20, 20))
for i, im in enumerate(ims):
    ImageDraw.Draw(im).text((6, H - 14), fs[i][1], fill=(255, 240, 120)); o.paste(im, (i % cols * (W + 6), i // cols * (H + 6)))
o.save(sys.argv[3], quality=90)`, JSON.stringify(files), String(cols), out]);
  fs.rmSync(dir, { recursive: true }); console.log(files.length + ' screens');
})();
