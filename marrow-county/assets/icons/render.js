// node render.js ITEMS.json OUTDIR [BODY.glb]
// A picture of everything that can be carried, on nothing, one file each; and who's carrying it, seen from in front, with
// each part of them its own colour (body.png) and how far off every bit of them is (depth.png). sheet.py puts them together.
// ITEMS.json: { name: { kind, parts: [ { glb, size: [x, y, z], at: [x, y, z, r00 ... r22] } ] } }.  THREE_DIR: where three is
const http = require('http'), fs = require('fs'), path = require('path'), { chromium } = require('playwright');
const [src, out, body] = process.argv.slice(2), T = process.env.THREE_DIR, items = JSON.parse(fs.readFileSync(src));
const files = [], id = f => { let i = files.indexOf(f); if (i < 0) i = files.push(f) - 1; return i; };
for (const k in items) for (const p of items[k].parts) p.glb = id(p.glb);
const who = body ? id(body) : -1;
const page = `<script type="importmap">{"imports":{"three":"/t/build/three.module.js","three/addons/":"/t/examples/jsm/"}}</script><script type=module>
import * as X from 'three'; import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
const L = new GLTFLoader(), got = {}, load = async i => got[i] ||= (await L.loadAsync('/g/' + i)).scene;
const r = new X.WebGLRenderer({ antialias: true, alpha: true, preserveDrawingBuffer: true }); r.setClearColor(0, 0);
const s = new X.Scene(); s.add(new X.HemisphereLight(0xfffaf0, 0x777064, 2.6));
const key = new X.DirectionalLight(0xfff0dd, 3.4); key.position.set(-2.2, 4, 4); s.add(key);
const rim = new X.DirectionalLight(0xcfe0ff, 1.6); rim.position.set(3, 1.5, -2); s.add(rim);
const V = (a) => new X.Vector3(...a);
window.shoot = async (name, x) => {
  r.setSize(512, 512, false);
  const g = new X.Group();
  for (const p of x.parts) {
    const o = (await load(p.glb)).clone(), b = new X.Box3().setFromObject(o), z = b.getSize(new X.Vector3()), c = b.getCenter(new X.Vector3());
    const k = x.icon ? new X.Vector3(1, 1, 1) : V(p.size).divide(z);
    const inner = new X.Group(); o.position.sub(c); inner.add(o); inner.scale.copy(k);
    const h = new X.Group(), a = p.at; h.matrixAutoUpdate = false; h.matrix.set(a[3], a[4], a[5], a[0], a[6], a[7], a[8], a[1], a[9], a[10], a[11], a[2], 0, 0, 0, 1); h.add(inner); g.add(h);
  }
  const b0 = new X.Box3().setFromObject(g), z = b0.getSize(new X.Vector3());
  const turn = new X.Group(); turn.add(g);
  const long = z.y > 1.7 * Math.max(x.head ? 0 : z.x, x.head ? 0 : z.z) && z.y > .7;
  if (x.turn) turn.rotation.set(...x.turn);
  else if (z.z > 1.35 * Math.max(z.x, z.y) || x.kind === 'tool' && z.z > z.y) { g.rotation.y = -Math.PI / 2 + .25; turn.rotation.set(.12, 0, z.z > 2 * z.y ? .62 : .22); }
  else if (x.kind === 'tool' || long) { g.rotation.y = (z.z > z.x ? Math.PI / 2 : 0) + .3; turn.rotation.set(0, 0, -.76); }
  else turn.rotation.set(.5, Math.PI - .55, 0), g.rotation.set(0, 0, 0);
  s.add(turn); turn.updateMatrixWorld(true);
  // as big as it'll go
  let x0 = 1e9, x1 = -1e9, y0 = 1e9, y1 = -1e9, z1 = -1e9; const v = new X.Vector3();
  turn.traverse(m => { if (m.isMesh) { const q = m.geometry.attributes.position; for (let i = 0; i < q.count; i++) { v.fromBufferAttribute(q, i).applyMatrix4(m.matrixWorld); x0 = Math.min(x0, v.x); x1 = Math.max(x1, v.x); y0 = Math.min(y0, v.y); y1 = Math.max(y1, v.y); z1 = Math.max(z1, v.z); } } });
  const w = Math.max(x1 - x0, y1 - y0) / 2 * 1.1, cx = (x0 + x1) / 2, cy = (y0 + y1) / 2;
  const cam = new X.OrthographicCamera(-w, w, w, -w, .01, 100); cam.position.set(cx, cy, z1 + 5);
  turn.traverse(m => { if (m.isMesh) { m.material = m.material.clone(); m.material.metalness = Math.min(.35, m.material.metalness); m.material.side = X.DoubleSide; } });
  r.render(s, cam); s.remove(turn); return r.domElement.toDataURL();
};
window.bones = async i => { const o = await load(i), n = []; o.traverse(b => { if (b.isBone) n.push(b.name); }); return n; };
window.stand = async (i, down) => {
  const W = 1024, H = 1536; r.setSize(W, H, false);
  const o = await load(i); let sk; o.traverse(m => { if (m.isSkinnedMesh) sk = m; });
  const at = {}; sk.skeleton.bones.forEach(b => at[b.name] = b);
  o.updateMatrixWorld(true);
  for (const side of ['L', 'R']) { const b = at['UpArm' + side];
    if (!b) { console.log('no arm', side); continue; }
    const q = new X.Quaternion(), p = new X.Quaternion(); b.getWorldPosition(new X.Vector3()); b.parent.getWorldQuaternion(p); b.getWorldQuaternion(q);
    const sx = Math.sign(b.getWorldPosition(new X.Vector3()).x), t = new X.Quaternion().setFromAxisAngle(new X.Vector3(0, 0, 1), -sx * down); b.quaternion.copy(p.invert().multiply(t).multiply(q)); }
  o.updateMatrixWorld(true);
  const part = n => /head|neck|jaw|eye/i.test(n) ? 0 : /arm|hand|fing|thumb/i.test(n) ? 2 : /thigh|shin|calf|knee|leg/i.test(n) ? 3 : /foot|toe|ankle/i.test(n) ? 4 : 1;
  const C = [[1, 0, 0], [0, 1, 0], [0, 0, 1], [1, 1, 0], [1, 0, 1]], n = sk.geometry.attributes.position.count, col = new Float32Array(n * 3), si = sk.geometry.attributes.skinIndex, sw = sk.geometry.attributes.skinWeight;
  for (let k = 0; k < n; k++) { const w = [0, 0, 0, 0, 0]; for (let j = 0; j < 4; j++) w[part(sk.skeleton.bones[si.getComponent(k, j)].name)] += sw.getComponent(k, j); col.set(C[w.indexOf(Math.max(...w))], k * 3); }
  sk.geometry.setAttribute('color', new X.BufferAttribute(col, 3));
  s.add(o); const cam = new X.OrthographicCamera(-2.12, 2.12, 6.36 - .13, -.13, .1, 40); cam.position.set(0, 0, 20);
  const was = sk.material, shots = [];
  sk.frustumCulled = false;
  const flat = new X.ShaderMaterial({ vertexColors: true, vertexShader: '#include <skinning_pars_vertex>\\nvarying vec3 c; void main(){ vec3 transformed = position;\\n#include <skinbase_vertex>\\n#include <skinning_vertex>\\n c = color; gl_Position = projectionMatrix * modelViewMatrix * vec4(transformed, 1.); }', fragmentShader: 'varying vec3 c; void main(){ gl_FragColor = vec4(step(.5, c), 1.); }' });
  sk.material = flat; r.render(s, cam); shots.push(r.domElement.toDataURL());
  sk.material = new X.MeshNormalMaterial(); r.render(s, cam); shots.push(r.domElement.toDataURL());
  s.remove(o); return shots;
};
window.ok = 1;</script>`;
const srv = http.createServer((q, a) => {
  const u = q.url; if (u === '/') { a.writeHead(200, { 'content-type': 'text/html' }); return a.end(page); }
  const f = u.startsWith('/t/') ? path.join(T, u.slice(3)) : files[+u.slice(3)]; if (!f || !fs.existsSync(f)) { a.writeHead(404); return a.end(); }
  a.writeHead(200, { 'content-type': f.endsWith('.js') ? 'text/javascript' : 'application/octet-stream' }); fs.createReadStream(f).pipe(a);
}).listen(0, async () => {
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] }), p = await b.newPage();
  p.on('console', m => console.log(m.text())); p.on('pageerror', e => console.log(e.message));
  await p.goto('http://127.0.0.1:' + srv.address().port); await p.waitForFunction('window.ok');
  const save = (n, d) => fs.writeFileSync(path.join(out, n + '.png'), Buffer.from(d.split(',')[1], 'base64'));
  fs.mkdirSync(out, { recursive: true });
  for (const k in items) if (items[k].parts.length) save(k, await p.evaluate(([k, x]) => window.shoot(k, x), [k, items[k]]));
  if (who >= 0) { console.log((await p.evaluate(i => window.bones(i), who)).join(' ')); const [m, n] = await p.evaluate(i => window.stand(i, .42), who); save('_body', m); save('_normal', n); }
  await b.close(); srv.close(); console.log(Object.keys(items).length + ' things');
});
