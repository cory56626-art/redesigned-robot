// node letters.js FONTSOURCE_DIR OUT_DIR : the lettering for the way in, white on black, for draw.py to paint with
const fs = require('fs'), path = require('path'), { chromium } = require('playwright');
const [fonts, out] = process.argv.slice(2);
const FACES = { carved: ['merriweather', 900], chalk: ['permanent-marker', 400] };
// name: width, height, and the lines: face, size, words, middle x, baseline y, space between, turned (degrees), stretched to this wide
const SETS = {
  board: [1024, 420, [['carved', 100, 'MARROW COUNTY', 512, 107, 2, 0, 770], ['carved', 38, 'EST. 1871   ·   POP. 4,212', 440, 218, 3, 0, 0]]],
  scrawl: [1024, 420, [['chalk', 112, 'IT LISTENS', 480, 386, 0, -2.2, 0]]],
  name: [1024, 420, [['carved', 214, 'MARROW', 512, 190, 0, 0, 960], ['carved', 170, 'COUNTY', 512, 366, 18, 0, 960]]],
};
(async () => {
  const b = await chromium.launch(), p = await b.newPage();
  for (const [k, [dir, w]] of Object.entries(FACES)) {
    const f = path.join(fonts, dir, 'files', `${dir}-latin-${w}-normal.woff2`);
    await p.evaluate(async ([k, d]) => { const f = new FontFace(k, `url(data:font/woff2;base64,${d})`); await f.load(); document.fonts.add(f); }, [k, fs.readFileSync(f).toString('base64')]);
  }
  for (const [name, [w, h, lines]] of Object.entries(SETS)) {
    const url = await p.evaluate(([w, h, lines]) => {
      const c = document.createElement('canvas'); c.width = w * 2; c.height = h * 2; const g = c.getContext('2d'); g.scale(2, 2);
      g.fillStyle = '#000'; g.fillRect(0, 0, w, h); g.fillStyle = '#fff'; g.textAlign = 'center';
      for (const [face, size, words, x, y, gap, turn, wide] of lines) {
        g.save(); g.translate(x, y); g.rotate(turn * Math.PI / 180); g.font = `${size}px ${face}`; g.letterSpacing = gap + 'px';
        if (wide) g.scale(wide / g.measureText(words).width, 1);
        g.fillText(words, 0, 0); g.restore();
      }
      return c.toDataURL('image/png');
    }, [w, h, lines]);
    fs.writeFileSync(path.join(out, name + '.png'), Buffer.from(url.split(',')[1], 'base64'));
  }
  await b.close();
})();
