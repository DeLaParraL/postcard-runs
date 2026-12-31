// Draws the PNGs in Assets/ from the vector art in Tools/art. Run: node Tools/render-art.js
const fs = require('fs'), path = require('path');
const { chromium } = require(require('child_process').execSync('npm root -g').toString().trim() + '/playwright');
const root = path.join(__dirname, '..');
const print = require('./print'), { scene, runner, pose, TIMES, ACTS, RUN } = require('./scenes');
// Postcards the runner has run into: where their feet are, and how tall they stand.
const VISITS = { canyon: [150, 246, 96], boulevard: [150, 250, 108], windmills: [120, 246, 92], blossom: [120, 248, 96], sunflowers: [190, 250, 96], maple: [150, 248, 98], lavender: [195, 250, 92], track: [120, 236, 92] };
const svg = n => {
  if (n.startsWith('today-')) return scene(...n.split('-').slice(1));
  const art = fs.readFileSync(path.join(__dirname, 'art', n + '.svg'), 'utf8');
  if (n.startsWith('days/')) return art;
  const visit = VISITS[n.replace('c-', '')];
  if (!visit) return print(art);
  const [x, y, u] = visit;
  return print(art).replace('</svg>', `<ellipse cx="${x + 3}" cy="${y + 2}" rx="${u * .24}" ry="3" fill="#000" opacity=".28"/>${runner(RUN, p => ({ x: x + p.x * u, y: y - u * .05 - p.y * u }), u)}</svg>`);
};
// The signs in some scenes use the app's headline font.
const font = `@font-face{font-family:'Barlow Condensed';font-weight:800;src:url(data:font/ttf;base64,${fs.readFileSync(path.join(root, 'Assets/Fonts/BarlowCondensed-Bold.ttf')).toString('base64')})}`;
const write = (cat, name, png, extra) => {
  const dir = path.join(root, 'Assets', cat, name);
  fs.mkdirSync(dir, { recursive: true });
  fs.writeFileSync(path.join(dir, 'image.png'), png);
  fs.writeFileSync(path.join(dir, 'Contents.json'), JSON.stringify({ images: [{ filename: 'image.png', ...extra }], info: { author: 'xcode', version: 1 } }, null, 2) + '\n');
};
// Paper fibers to lay over cards. It tiles, so the noise has to match at its edges.
const grain = async browser => {
  const page = await browser.newPage({ viewport: { width: 200, height: 200 }, deviceScaleFactor: 2 });
  await page.setContent(`<style>*{margin:0}</style><svg width="200" height="200" style="display:block"><filter id="g" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency=".8" numOctaves="3" stitchTiles="stitch"/><feColorMatrix values="0 0 0 0 .45 0 0 0 0 .3 0 0 0 0 .2 .5 0 0 0 -.2"/></filter><rect width="200" height="200" filter="url(#g)"/></svg>`);
  const png = await page.screenshot({ omitBackground: true });
  await page.close();
  return png;
};
(async () => {
  const browser = await chromium.launch({ ...(process.env.CHROME ? { executablePath: process.env.CHROME } : {}) });
  const shot = async (n, w, h, scale, css = '', transparent = false, edit = s => s) => {
    const page = await browser.newPage({ viewport: { width: w, height: h }, deviceScaleFactor: scale });
    await page.setContent(`<style>${font}*{margin:0}body{overflow:hidden;width:${w}px;height:${h}px}svg{display:block;width:${w}px;height:auto;${css}}</style>${edit(svg(n))}`);
    await page.evaluate(() => document.fonts.ready);
    const png = await page.screenshot({ omitBackground: transparent });
    await page.close();
    return png;
  };
  // One size for every screen. Marking it 3x would leave it out on the Watch and on smaller iPhones.
  const x3 = { idiom: 'universal' };
  for (const t of Object.keys(TIMES)) for (const a of ACTS) write('App.xcassets', `today-${t}-${a}.imageset`, await shot(`today-${t}-${a}`, 390, 280, 3), x3);
  write('App.xcassets', 'paper-grain.imageset', await grain(browser), { ...x3, scale: '2x' });
  const cards = { 'card-city': ['c-city'], 'card-morning': ['c-morning'], 'card-beach': ['c-beach'], 'card-pier': ['c-pier'],
    // Color changes of four scenes, used as pictures for lessons.
    'card-city-teal': ['c-city', 'hue-rotate(-95deg)'], 'card-pier-night': ['c-pier', 'hue-rotate(-60deg) brightness(.72)'],
    'card-pier-dawn': ['c-pier', 'hue-rotate(35deg) brightness(1.12) saturate(.8)'], 'card-morning-violet': ['c-morning', 'hue-rotate(60deg)'],
    'card-beach-night': ['c-beach', 'hue-rotate(62deg) brightness(.62)'], 'card-beach-gold': ['c-beach', 'hue-rotate(28deg) saturate(1.1)'] };
  for (const n of ['lighthouse', 'funfair', 'flamingos', 'canyon', 'balloons', 'diner', 'bridge', 'aurora', 'hammock', 'finish',
    'boulevard', 'marina', 'wave', 'waterfall', 'observatory', 'reef', 'windmills',
    'arcade', 'blossom', 'campfire', 'coaster', 'drivein', 'dunes', 'fifty', 'fourtrees', 'frogpond', 'hundred', 'iceberg', 'koi', 'lanterns', 'lavender', 'library', 'mailplane', 'maple', 'midnight', 'midsun', 'pumpkins', 'race-5k', 'race-10k', 'race-half', 'race-marathon', 'rooftop', 'rowhouses', 'signpost', 'snowvillage', 'space', 'stadium', 'storm', 'sunflowers', 'track', 'train', 'treasure', 'truenorth', 'volcano', 'whalemoon', 'year']) cards['card-' + n] = ['c-' + n];
  for (const [name, [src, f]] of Object.entries(cards)) write('App.xcassets', `${name}.imageset`, await shot(src, 390, 260, 3, f ? `filter:${f}` : ''), x3);
  // Each day's stamp picture. The app draws the paper, colors and date around it.
  for (const file of fs.readdirSync(path.join(__dirname, 'art/days')).filter(f => f.endsWith('.svg'))) {
    const n = file.replace('.svg', '');
    write('Shared.xcassets', `day-${n}.imageset`, await shot('days/' + n, 100, 100, 2, '', true), x3);
  }
  const crop = box => s => s.replace(/viewBox="[^"]*"/, `viewBox="${box}"`).replace(/width="390" height="280"/, '');
  write('Widget.xcassets', 'scene-run-small.imageset', await shot('today-sunset-run', 170, 170, 3, '', false, crop('60 0 280 280')), x3);
  write('Widget.xcassets', 'scene-rest-small.imageset', await shot('today-night-rest', 170, 170, 3, '', false, crop('55 0 280 280')), x3);
  const icon = await shot('today-sunset-run', 512, 512, 2, '', false, crop('92 58 208 208'));
  write('App.xcassets', 'AppIcon.appiconset', icon, { idiom: 'universal', platform: 'ios', size: '1024x1024' });
  write('Watch.xcassets', 'AppIcon.appiconset', icon, { idiom: 'universal', platform: 'watchos', size: '1024x1024' });
  for (const c of ['App', 'Shared', 'Widget', 'Watch']) fs.writeFileSync(path.join(root, 'Assets', c + '.xcassets', 'Contents.json'), '{"info":{"author":"xcode","version":1}}\n');
  await browser.close();
})();
