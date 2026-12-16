// Pixel scenery is baked once per region. All three layers scroll in world
// coordinates, independently of the foreground zoom and the celestial arc.
import { mulberry32 } from '../utils.js?v=moonkeep-1';

const WIDTH = 1024, HEIGHT = 240;
const strips = new Map();

// Peak light, shadow, snow, distant treeline, near treeline, valley haze.
const palettes = {
  forest: ['#9ad0f8', '#668fd1', '#fff9ea', '#4779ad', '#205475', '#95e5e3'],
  frostpine: ['#c7edff', '#7898d4', '#ffffff', '#647cb8', '#345187', '#cff6ff'],
  jungle: ['#85d7cc', '#49979d', '#d6ffd9', '#267e86', '#165261', '#9bf8cd'],
  corrupt: ['#bc82d7', '#76449a', '#ffcaeb', '#573574', '#321f50', '#dd85eb'],
  mesh: ['#c57267', '#733c57', '#ffc294', '#622f47', '#321e35', '#ef9477'],
  dunes: ['#ffd28c', '#c77d66', '#fff1bd', '#b0685d', '#7d4751', '#ffcf8f'],
  ocean: ['#9cdaf5', '#699bd4', '#efffff', '#4a8ec6', '#2a6796', '#9ceafa'],
};
const regions = { snowyTaiga: 'frostpine', infestedOcean: 'corrupt', whirringOcean: 'mesh' };

// Periodic ridged noise. Integer frequencies make the ends meet.
function ridge(x, frequency, phase) {
  return Math.abs(Math.sin(x * Math.PI * frequency / WIDTH + phase));
}

function peaks(g, key, pal, rand) {
  const desert = key === 'dunes', sea = key === 'ocean';
  const h = (x) => {
    const n = 70 * ridge(x, 5, 1.5) + 29 * ridge(x, 13, 1.3)
      + 10 * ridge(x, 31, 1) + 4 * ridge(x, 89, 3) + 2 * ridge(x, 211, 4);
    if (sea) return 150 + n * .22;
    if (desert) return 101 + Math.floor(n / 18) * 9 + ridge(x, 12, 1) * 4;
    return 38 + n + (key === 'frostpine' ? -25 : 0);
  };
  // Slice the skyline into facets. Shorter slopes break up the snow line
  // and leave slivers of exposed rock on the sunward face.
  for (let x = 0; x < WIDTH; x++) {
    const y = Math.round(h(x));
    const light = h(x - 7) > h(x + 7);
    const edge = Math.floor(3 + rand() * 3 + 9 * ridge(x, 46, 1));
    g.fillStyle = pal[1]; g.fillRect(x, y, 1, HEIGHT - y);
    g.fillStyle = pal[0];
    if (light) g.fillRect(x, y, 1, edge + 16 + Math.floor(10 * ridge(x, 30, 0)));
    if (h(x - 2) > h(x + 1)) g.fillRect(x, y, 1, edge);
    if (y < 98 && (key === 'forest' || key === 'frostpine')) {
      g.fillStyle = light ? pal[2] : '#c6e6fc';
      g.fillRect(x, y, 1, Math.min(98 - y, light ? edge : Math.ceil(edge / 3)));
    }
  }
}

function stronghold(g, x, y, pal, key) {
  const industrial = key === 'mesh', sand = key === 'dunes';
  for (const [dx, w, h] of [[-22, 7, 23], [17, 8, 32], [-12, 8, 37], [0, 11, 48], [9, 6, 22]]) {
    const top = y - h;
    g.fillStyle = pal[3]; g.fillRect(x + dx, top, w, h + 15);
    g.fillRect(x + dx - 1, top, w + 2, 3);
    g.fillStyle = pal[0]; g.fillRect(x + dx, top + 3, 2, h - 3);
    for (let i = 0; i < h / 10; i++) {
      g.fillStyle = i % 2 ? '#ffe9a6' : pal[4];
      g.fillRect(x + dx + 4, top + i * 8 + 4, 1, 3);
    }
    g.fillStyle = pal[3];
    if (industrial || sand) {
      for (let i = 0; i <= w; i += 3) g.fillRect(x + dx + i - 1, top - 2, 2, 2);
    } else {
      for (let i = 0; i <= w; i++) g.fillRect(x + dx + i, top, 1, -2 - 3 * Math.min(i, w - i));
      g.fillRect(x + dx + (w >> 1), top - w * 2, 1, w);
      g.fillStyle = pal[1]; g.fillRect(x + dx + (w >> 1), top - w * 2, 6, 3);
    }
  }
  g.fillStyle = pal[3]; g.fillRect(x - 20, y - 15, 40, 24);
}

function foothills(g, key, pal, rand, near) {
  const yAt = x => Math.round((near ? 155 : 122) + (near ? 19 : 23) *
    ridge(x, near ? 7 : 4, 2) + 8 * ridge(x, 19, 3) + (key === 'ocean' ? 35 : 0));
  if (!near && key !== 'ocean') {
    for (const x of [140, 630]) stronghold(g, x, yAt(x), pal, key);
  }
  g.fillStyle = pal[near ? 4 : 3];
  for (let x = 0; x < WIDTH; x++) {
    const y = yAt(x);
    g.fillRect(x, y, 1, HEIGHT - y);
    if (key === 'ocean' || key === 'dunes' || x < 8 || x >= WIDTH - 8) continue;
    if (rand() > (near ? .19 : .32)) continue;
    const h = Math.floor((near ? 43 : 18) * (.24 + rand() ** 2));
    g.fillRect(x, y - h, 1, h);
    if (key === 'jungle') {
      for (let j = 0; j < 4; j++) g.fillRect(x - 3 - j, y - h + j * 2, 7 + 2 * j, 3);
    } else if (key === 'mesh') {
      g.fillRect(x - 2, y - h + 6, 5, h);
      g.fillRect(x - 3, y - h + 3, 7, 1);
    } else {
      for (let j = 3; j < h; j += 2) {
        const w = Math.round(j * .16 * (.5 + rand() * .7));
        g.fillRect(x - w, y - h + j, 2 * w + 1, 2);
        g.fillRect(x - w - 1, y - h + j + 2, w + 1, 1);
      }
    }
  }
}

function strip(key, layer) {
  const id = key + layer;
  if (strips.has(id)) return strips.get(id);
  const cv = document.createElement('canvas');
  cv.width = WIDTH; cv.height = HEIGHT;
  const g = cv.getContext('2d');
  const rand = mulberry32(781 + layer);
  const pal = palettes[key];
  if (!layer) peaks(g, key, pal, rand);
  else foothills(g, key, pal, rand, layer === 2);
  const mist = g.createLinearGradient(0, [68, 112, 133][layer], 0, [145, 166, 212][layer]);
  mist.addColorStop(0, pal[5] + '00');
  mist.addColorStop(1, pal[5] + (layer === 2 ? '88' : 'ef'));
  g.globalCompositeOperation = 'source-atop';
  g.fillStyle = mist;
  g.fillRect(0, 0, WIDTH, HEIGHT);
  strips.set(id, cv);
  return cv;
}

export function drawLandscape(ctx, world, width, height, camX, camTx, horizon, depth, sky) {
  if (depth >= 1 || horizon < 0) return;
  const weights = new Map();
  for (let dx = -32; dx <= 32; dx += 2) {
    const biome = world.surfaceBiomeAt(camTx + dx);
    const region = regions[biome] || biome;
    const key = palettes[region] ? region : 'forest';
    const weight = 33 - Math.abs(dx);
    weights.set(key, (weights.get(key) || 0) + weight);
  }
  const total = [...weights.values()].reduce((sum, w) => sum + w, 0);
  const scale = height / 350;
  const span = Math.round(WIDTH * scale);
  ctx.save();
  for (const [key, weight] of weights) {
    ctx.globalAlpha = weight / total * (1 - depth) * (1 - sky.nightAmount * .38);
    for (let layer = 0; layer < 3; layer++) {
      const y = Math.round((horizon - height * .5) * (.09 + .16 * layer));
      const offset = Math.round(camX * [.06, .16, .32][layer] * scale - width / 2);
      const image = strip(key, layer);
      for (let x = -((offset % span + span) % span); x < width; x += span) {
        ctx.drawImage(image, x, y, span, Math.ceil(HEIGHT * scale));
      }
    }
  }
  ctx.restore();
}
