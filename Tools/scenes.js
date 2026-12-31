// Draws the picture on today's postcard: four times of day, and the runner running, walking, getting stronger or resting.
// The app draws the same runner in Shared/RunnerFigure.swift, so change both together.
const S = 390, H = 280, D = Math.PI / 180;
const move = (p, l, a) => ({ x: p.x + l * Math.sin(a * D), y: p.y - l * Math.cos(a * D) });

/** Joints from angles, as in MovePose.swift. 0 is straight down, 90 is right, 180 is up. */
function pose({ t, h = t, n, f, a, b }) {
  const hip = { x: 0, y: 0 }, leg = g => { const k = move(hip, .245, g[0]), an = move(k, .235, g[1]); return [hip, k, an, move(an, .09, g[2])]; };
  const chest = move(hip, .285, t), arm = g => { const e = move(chest, .155, g[0]); return [chest, e, move(e, .145, g[1])]; };
  const j = { torso: [hip, chest], near: leg(n), far: leg(f), a: arm(a), b: arm(b), head: move(move(hip, .31, t), .085, h) };
  const low = Math.min(...[...j.near, ...j.far].map(p => p.y)) - .03;
  const up = p => ({ x: p.x, y: p.y - low });
  return Object.fromEntries(Object.entries(j).map(([k, v]) => [k, Array.isArray(v) ? v.map(up) : up(v)]));
}

const KIT = { skin: '#8a4a34', skinFar: '#6b3528', hair: '#24103c', top: '#ffb53d', shorts: '#4a1f86', shortsFar: '#371466', shoe: '#ff3f8e', shoeFar: '#c4266b', band: '#3fd6c4' };

/** The runner, in SVG. `at` turns a joint into a point on the picture, and `u` is the runner's height there. */
function runner(j, at, u, kit = KIT) {
  let out = '';
  const n = v => v.toFixed(2);
  const limb = (p, q, r1, r2, color) => {
    const a = at(p), b = at(q); r1 *= u; r2 *= u;
    const d = Math.max(Math.hypot(b.x - a.x, b.y - a.y), .001), dir = Math.atan2(b.y - a.y, b.x - a.x), lean = Math.acos(Math.min(Math.max((r1 - r2) / d, -1), 1));
    const e = (c, r, g) => `${n(c.x + r * Math.cos(g))} ${n(c.y + r * Math.sin(g))}`;
    out += `<path fill="${color}" d="M${e(a, r1, dir + lean)}A${n(r1)} ${n(r1)} 0 1 1 ${e(a, r1, dir - lean)}L${e(b, r2, dir - lean)}A${n(r2)} ${n(r2)} 0 0 1 ${e(b, r2, dir + lean)}Z"/><circle fill="${color}" cx="${n(a.x)}" cy="${n(a.y)}" r="${n(r1)}"/><circle fill="${color}" cx="${n(b.x)}" cy="${n(b.y)}" r="${n(r2)}"/>`;
  };
  const mix = (p, q, k) => ({ x: p.x + (q.x - p.x) * k, y: p.y + (q.y - p.y) * k });
  const leg = (l, skin, shorts, shoe) => {
    limb(l[1], mix(l[1], l[2], .35), .036, .039, skin);
    limb(mix(l[1], l[2], .35), l[2], .039, .021, skin);
    limb(l[0], l[1], .058, .037, skin);
    const back = mix(l[2], l[3], -.3);
    limb(mix(l[2], l[1], .1), l[2], .024, .026, '#fff4dc');
    limb(back, l[3], .027, .021, shoe);
    limb(l[2], mix(l[2], l[3], .6), .029, .024, shoe);
    limb(l[0], mix(l[0], l[1], .55), .066, .062, shorts);
  };
  const arm = (a, skin) => { limb(a[0], a[1], .033, .026, skin); limb(a[1], a[2], .026, .019, skin); limb(a[2], a[2], .026, .026, skin); };
  arm(j.b, kit.skinFar);
  leg(j.far, kit.skinFar, kit.shortsFar, kit.shoeFar);
  leg(j.near, kit.skin, kit.shorts, kit.shoe);
  const [hip, chest] = j.torso;
  limb(chest, j.head, .03, .03, kit.skin);
  limb(hip, mix(hip, chest, .2), .064, .062, kit.shorts);
  limb(mix(hip, chest, .28), mix(hip, chest, .92), .058, .07, kit.top);
  // The head has its own directions: up from the chest, and forward to where the face points.
  const len = Math.hypot(j.head.x - chest.x, j.head.y - chest.y), up = { x: (j.head.x - chest.x) / len, y: (j.head.y - chest.y) / len }, fw = { x: up.y, y: -up.x };
  const h = (f, v) => ({ x: j.head.x + fw.x * f + up.x * v, y: j.head.y + fw.y * f + up.y * v });
  const dot = (f, v, r, c) => limb(h(f, v), h(f, v), r, r, c);
  limb(h(.0, -.01), h(.014, -.03), .062, .046, kit.skin);
  dot(.064, -.012, .013, kit.skin);
  for (const [f, v, r] of [[.03, .066, .034], [-.008, .08, .042], [-.048, .058, .042], [-.066, .02, .034], [-.056, -.016, .024]]) dot(f, v, r, kit.hair);
  const p = at(h(.06, .03)), q = at(h(-.082, .008));
  out += `<path d="M${n(p.x)} ${n(p.y)}L${n(q.x)} ${n(q.y)}" stroke="${kit.band}" stroke-width="${n(.026 * u)}" stroke-linecap="round"/>`;
  for (const [dv, bend] of [[-.02, .03], [.02, .045]]) {
    const c = at(h(-.13, .02 + bend)), e = at(h(-.2, dv));
    out += `<path d="M${n(q.x)} ${n(q.y)}Q${n(c.x)} ${n(c.y)} ${n(e.x)} ${n(e.y)}" fill="none" stroke="${kit.band}" stroke-width="${n(.02 * u)}" stroke-linecap="round"/>`;
  }
  arm(j.a, kit.skin);
  return out;
}

const POSES = {
  run: pose({ t: 171, h: 176, n: [50, -28, 78], f: [-20, -62, 22], a: [-46, 44], b: [38, 128] }),
  walk: pose({ t: 178, n: [24, 12, 104], f: [-14, -34, 58], a: [-26, 4], b: [22, 48] }),
  strength: pose({ t: 144, h: 158, n: [80, -20, 90], f: [76, -18, 90], a: [86, 92], b: [88, 94] }),
};

const TIMES = {
  sunrise: { sky: ['#5b6fd0', '#a98be0', '#ffa9b0', '#ffd08f'], sun: '#fff1c4', ring: '#ffe3a8', far: '#e27fa8', hill: '#a04c9c', near: '#5f2a86', road: '#33144f', line: '#ffc861', palm: '#3a1558' },
  day: { sky: ['#2fa9cf', '#55c3d6', '#8fdcd6', '#d3f0cf'], sun: '#fff6cf', ring: '#e9f7c9', far: '#5cc0a8', hill: '#1f8a78', near: '#14635f', road: '#3a1a55', line: '#ffc861', palm: '#0d4a4a' },
  sunset: { sky: ['#3a1a78', '#8a2a92', '#e0357f', '#ff7a4d'], sun: '#ffc861', ring: '#ff9a55', far: '#b5287f', hill: '#741f7c', near: '#451463', road: '#220b3a', line: '#ffc861', palm: '#1f0a35' },
  night: { sky: ['#140a3a', '#221457', '#35217a', '#54349a'], sun: '#fff1d6', ring: '#6b4ab5', far: '#4a2f94', hill: '#33206f', near: '#22134f', road: '#120726', line: '#3fd6c4', palm: '#0e0522' },
};

function palm(x, y, h, side, color) {
  const top = { x: x + side * h * .15, y: y - h };
  let s = `<path fill="${color}" d="M${x - h * .024} ${y}Q${x - h * .01} ${y - h * .6} ${top.x - h * .011} ${top.y}L${top.x + h * .013} ${top.y}Q${x + h * .035} ${y - h * .6} ${x + h * .034} ${y}Z"/>`;
  for (const [a, l] of [[-176, .36], [-152, .42], [-124, .33], [-90, .25], [-56, .33], [-28, .42], [-4, .36]]) {
    const r = a * D, k = h * l, tip = [top.x + Math.cos(r) * k, top.y + Math.sin(r) * k * .62 + k * .36], m = [top.x + Math.cos(r) * k * .55, top.y + Math.sin(r) * k * .62 - h * .02];
    s += `<path fill="${color}" d="M${top.x} ${top.y}Q${m[0]} ${m[1] - h * .06} ${tip[0]} ${tip[1]}Q${m[0]} ${m[1] + h * .055} ${top.x} ${top.y + h * .02}Z"/>`;
  }
  return s;
}

function scene(time, act) {
  const c = TIMES[time], g = 214, night = time === 'night';
  let s = `<svg xmlns="http://www.w3.org/2000/svg" width="${S}" height="${H}" viewBox="0 0 ${S} ${H}" preserveAspectRatio="xMidYMid slice">`;
  // A smooth sky, a glowing sun, and hills that get darker toward the road.
  const fade = (id, a, b) => `<linearGradient id="${id}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${a}"/><stop offset="1" stop-color="${b}"/></linearGradient>`;
  s += `<defs><linearGradient id="sky" x1="0" y1="0" x2="0" y2="1">${c.sky.map((x, i) => `<stop offset="${[0, .3, .52, .7][i]}" stop-color="${x}"/>`).join('')}</linearGradient>${fade('sun', c.sun, night ? '#d9c8ff' : time === 'sunset' ? '#ff4f9a' : c.ring)}${fade('far', c.far, c.hill)}${fade('hill', c.hill, c.near)}${fade('near', c.near, c.road)}<radialGradient id="glow"><stop offset=".3" stop-color="${c.ring}" stop-opacity=".75"/><stop offset="1" stop-color="${c.ring}" stop-opacity="0"/></radialGradient></defs>`;
  s += `<rect width="${S}" height="${H}" fill="url(#sky)"/>`;
  if (night) for (let i = 0; i < 26; i++) s += `<circle cx="${(i * 97 + 31) % 390}" cy="${(i * 53 + 11) % 120}" r="${i % 4 ? 1 : 1.9}" fill="#fff1d6"/>`;
  const sun = act === 'rest' ? [195, 132, 46] : night ? [232, 124, 54] : time === 'day' ? [300, 78, 38] : [262, 150, 66];
  s += `<circle cx="${sun[0]}" cy="${sun[1]}" r="${sun[2] * 2.1}" fill="url(#glow)"/><circle cx="${sun[0]}" cy="${sun[1]}" r="${sun[2]}" fill="url(#sun)"/>`;
  if (night) s += `<circle cx="${sun[0] - 12}" cy="${sun[1] - 8}" r="7" fill="${c.ring}" opacity=".35"/><circle cx="${sun[0] + 24}" cy="${sun[1] - 22}" r="4.5" fill="${c.ring}" opacity=".35"/>`;
  if (time === 'day') for (const [x, y, k] of [[52, 112, 1], [214, 60, .7]]) s += `<path fill="#fff6e4" transform="translate(${x} ${y}) scale(${k})" d="M0 0h74a12 12 0 0 0-10-19 20 20 0 0 0-36-7A15 15 0 0 0 9-14 8 8 0 0 0 0 0Z"/>`;
  if (time === 'sunrise') for (const [x, y] of [[176, 76], [196, 88], [160, 92]]) s += `<path d="M${x - 7} ${y - 3}q4-3 7 2q3-5 7-2" fill="none" stroke="${c.palm}" stroke-width="2" stroke-linecap="round"/>`;
  s += `<path fill="url(#far)" d="M0 186Q50 158 104 180T210 178T320 172T390 184V${H}H0Z"/><path fill="url(#hill)" d="M0 200Q70 176 140 198T280 194T390 200V${H}H0Z"/>`;
  s += `<path fill="url(#near)" d="M0 ${g - 3}Q100 ${g - 12} 200 ${g - 4}T390 ${g - 6}V${H}H0Z"/>`;
  if (act === 'rest') {
    s += `<rect y="${g + 14}" width="${S}" height="80" fill="${c.road}"/>` + palm(64, g + 26, 158, .5, c.palm) + palm(326, g + 26, 150, -.5, c.palm);
    // The hammock hangs between the palms, with the runner lying along its curve.
    const at = p => ({ x: p.x, y: p.y }), P = (x, y) => ({ x, y });
    const u = 172;
    const j = { torso: [P(196, 193), P(150, 172)], near: [P(198, 192), P(240, 181), P(268, 160), P(274, 146)], far: [P(196, 192), P(232, 160), P(254, 190), P(266, 184)], a: [P(148, 174), P(170, 190), P(193, 182)], b: [P(150, 170), P(122, 150), P(136, 146)], head: P(132, 157) };
    const flip = q => P(q.x / u, -q.y / u), f = Object.fromEntries(Object.entries(j).map(([k, v]) => [k, Array.isArray(v) ? v.map(flip) : flip(v)]));
    s += `<path d="M76 118L104 160M314 126L288 160" stroke="${c.sun}" stroke-width="2.4"/><path fill="#c4266b" d="M102 158Q196 222 290 158Q196 200 102 158Z"/>`;
    s += runner(f, p => P(p.x * u, -p.y * u), u);
    s += `<path fill="#ff3f8e" d="M102 158Q196 250 290 158Q196 214 102 158Z"/><path fill="none" stroke="#ffc861" stroke-width="4" d="M107 166Q196 239 285 166"/>`;
  } else {
    s += `<rect y="${g + 6}" width="${S}" height="80" fill="${c.road}"/>`;
    for (let i = 0; i < 7; i++) s += `<rect x="${i * 64 - 22}" y="${g + 44}" width="36" height="5" fill="${c.line}"/>`;
    s += palm(38, g + 10, 142, 1, c.palm) + palm(352, g + 8, 118, -1, c.palm);
    const u = act === 'strength' ? 178 : 168, x = act === 'strength' ? 178 : 190, y = g + 32;
    s += `<ellipse cx="${x + 4}" cy="${y + 1}" rx="${u * .24}" ry="5" fill="#000" opacity=".28"/>`;
    const lift = act === 'run' ? 9 : 0;
    s += runner(POSES[act], p => ({ x: x + p.x * u, y: y - lift - p.y * u }), u);
  }
  return s + '</svg>';
}
module.exports = { scene, RUN: POSES.run, runner, pose, KIT, TIMES, ACTS: ['run', 'walk', 'strength', 'rest'] };
