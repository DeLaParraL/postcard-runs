// Draws the PNGs in Assets/ from the vector art in Tools/art. Run: node Tools/render-art.js
const fs = require('fs'), path = require('path');
const { chromium } = require(require('child_process').execSync('npm root -g').toString().trim() + '/playwright');
const root = path.join(__dirname, '..');
const svg = n => fs.readFileSync(path.join(__dirname, 'art', n + '.svg'), 'utf8');
// The signs in some scenes use the app's headline font.
const font = `@font-face{font-family:'Barlow Condensed';font-weight:800;src:url(data:font/ttf;base64,${fs.readFileSync(path.join(root, 'Assets/Fonts/BarlowCondensed-Bold.ttf')).toString('base64')})}`;
const write = (cat, name, png, extra) => {
  const dir = path.join(root, 'Assets', cat, name);
  fs.mkdirSync(dir, { recursive: true });
  fs.writeFileSync(path.join(dir, 'image.png'), png);
  fs.writeFileSync(path.join(dir, 'Contents.json'), JSON.stringify({ images: [{ filename: 'image.png', ...extra }], info: { author: 'xcode', version: 1 } }, null, 2) + '\n');
};
(async () => {
  const browser = await chromium.launch({ executablePath: process.env.CHROME || '/usr/bin/google-chrome' });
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
  for (const s of ['run', 'rest', 'sunrise', 'day']) write('App.xcassets', `scene-${s}.imageset`, await shot(s, 390, 560, 3), x3);
  const cards = { 'card-city': ['c-city'], 'card-morning': ['c-morning'], 'card-beach': ['c-beach'], 'card-pier': ['c-pier'],
    // Color changes of four scenes, used as pictures for lessons.
    'card-city-teal': ['c-city', 'hue-rotate(-95deg)'], 'card-pier-night': ['c-pier', 'hue-rotate(-60deg) brightness(.72)'],
    'card-pier-dawn': ['c-pier', 'hue-rotate(35deg) brightness(1.12) saturate(.8)'], 'card-morning-violet': ['c-morning', 'hue-rotate(60deg)'],
    'card-beach-night': ['c-beach', 'hue-rotate(62deg) brightness(.62)'], 'card-beach-gold': ['c-beach', 'hue-rotate(28deg) saturate(1.1)'] };
  for (const n of ['lighthouse', 'funfair', 'flamingos', 'canyon', 'balloons', 'diner', 'bridge', 'aurora', 'hammock', 'finish',
    'boulevard', 'marina', 'wave', 'waterfall', 'observatory', 'reef', 'windmills']) cards['card-' + n] = ['c-' + n];
  for (const [name, [src, f]] of Object.entries(cards)) write('App.xcassets', `${name}.imageset`, await shot(src, 390, 260, 3, f ? `filter:${f}` : ''), x3);
  // Each way of earning a stamp has its own pictures. The counts match Stamp.Source.pictures.
  const stamps = ['run-1', 'run-2', 'run-3', 'walk-1', 'walk-2', 'strength-1', 'strength-2', 'lesson-1', 'lesson-2', 'rest-1', 'rest-2'];
  for (const n of stamps) write('Shared.xcassets', `stamp-${n}.imageset`, await shot('stamp-' + n, 176, 211, 3, '', true), x3);
  // The rest stamps with gold paper, for a rest day with a lesson.
  const gold = s => s.replace('#fff7ec', 'url(#gold)').replace('<defs>', '<defs><linearGradient id="gold" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#ffe9a3"/><stop offset=".45" stop-color="#f2b632"/><stop offset=".6" stop-color="#ffe08a"/><stop offset="1" stop-color="#d9921a"/></linearGradient>');
  for (const n of ['rest-1', 'rest-2']) write('Shared.xcassets', `stamp-gold-${n}.imageset`, await shot('stamp-' + n, 176, 211, 3, '', true, gold), x3);
  for (const s of ['run', 'rest']) write('Widget.xcassets', `scene-${s}-small.imageset`, await shot(s, 170, 170, 3, 'margin-top:-58px'), x3);
  const icon = await shot('run', 512, 512, 2, 'width:760px;max-width:none;margin:-300px 0 0 -124px');
  write('App.xcassets', 'AppIcon.appiconset', icon, { idiom: 'universal', platform: 'ios', size: '1024x1024' });
  write('Watch.xcassets', 'AppIcon.appiconset', icon, { idiom: 'universal', platform: 'watchos', size: '1024x1024' });
  for (const c of ['App', 'Shared', 'Widget', 'Watch']) fs.writeFileSync(path.join(root, 'Assets', c + '.xcassets', 'Contents.json'), '{"info":{"author":"xcode","version":1}}\n');
  await browser.close();
})();
