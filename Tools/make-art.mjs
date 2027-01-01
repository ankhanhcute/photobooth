// Draws the cute stickers and the app icon, and writes them to the asset catalog.
// Each sticker is a small SVG below. To add one, draw it in a 100 x 100 box,
// run `node Tools/make-art.mjs`, and list it in CuteStickers.swift.
// Needs Playwright with Chromium: npm install playwright && npx playwright install chromium
import { createRequire } from 'node:module';
import { mkdirSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const { chromium } = createRequire(import.meta.url)('playwright');
const assets = join(dirname(fileURLToPath(import.meta.url)), '../photobooth/Assets.xcassets');

// MARK: Shared pieces

const ink = '#4a3540';
const heart = (x, y, s, fill, extra = '') =>
  `<path transform="translate(${x} ${y}) scale(${s})" fill="${fill}" ${extra} d="M0 9C-3 5-11 1-11-5C-11-9-8-11-5.5-11C-3-11-1-9.5 0-7.500C1-9.5 3-11 5.5-11C8-11 11-9 11-5C11 1 3 5 0 9Z"/>`;
const ellipse = (x, y, rx, ry, fill, extra = '') => `<ellipse cx="${x}" cy="${y}" rx="${rx}" ry="${ry}" fill="${fill}" ${extra}/>`;
const circle = (x, y, r, fill, extra = '') => ellipse(x, y, r, r, fill, extra);
const line = (d, color = ink, width = 2.5) =>
  `<path d="${d}" fill="none" stroke="${color}" stroke-width="${width}" stroke-linecap="round" stroke-linejoin="round"/>`;
const shine = (x, y, rx = 5, ry = 3, turn = -35) =>
  `<ellipse cx="${x}" cy="${y}" rx="${rx}" ry="${ry}" fill="#fff" opacity=".75" transform="rotate(${turn} ${x} ${y})"/>`;

/** Dot eyes, a small smile and blushing cheeks, centered on x, y. */
const face = (x, y, { gap = 11, eye = 3, cheek = '#ff9db5', smile = true } = {}) => [
  ...[-1, 1].map(side => circle(x + side * gap, y, eye, ink) + circle(x + side * gap - 0.9, y - 1, eye * 0.35, '#fff')
    + ellipse(x + side * (gap + 6), y + 6, 4.2, 2.8, cheek, 'opacity=".8"')),
  smile ? line(`M${x - 4} ${y + 4}Q${x - 2} ${y + 7.5} ${x} ${y + 4}Q${x + 2} ${y + 7.5} ${x + 4} ${y + 4}`, ink, 2) : '',
].join('');

const petals = (x, y, count, distance, rx, ry, fill, start = 0) =>
  Array.from({ length: count }, (_, i) =>
    `<ellipse cx="${x}" cy="${y - distance}" rx="${rx}" ry="${ry}" fill="${fill}" transform="rotate(${start + i * 360 / count} ${x} ${y})"/>`).join('');

const star = (x, y, r, fill, inner = 0.55) => {
  const points = Array.from({ length: 10 }, (_, i) => {
    const angle = i * Math.PI / 5 - Math.PI / 2, radius = i % 2 ? r * inner : r;
    return `${(x + Math.cos(angle) * radius).toFixed(1)},${(y + Math.sin(angle) * radius).toFixed(1)}`;
  }).join(' ');
  return `<polygon points="${points}" fill="${fill}" stroke="${fill}" stroke-width="${r * 0.28}" stroke-linejoin="round"/>`;
};
const twinkle = (x, y, r, fill) =>
  `<path fill="${fill}" d="M${x} ${y - r}Q${x + r * 0.15} ${y - r * 0.15} ${x + r} ${y}Q${x + r * 0.15} ${y + r * 0.15} ${x} ${y + r}Q${x - r * 0.15} ${y + r * 0.15} ${x - r} ${y}Q${x - r * 0.15} ${y - r * 0.15} ${x} ${y - r}Z"/>`;

const bow = (main, dark) => `
  <path fill="${dark}" d="M46 54L30 84L42 80L48 88L54 58ZM54 54L70 84L58 80L52 88L46 58Z"/>
  <path fill="${main}" d="M50 48C40 28 16 20 11 30C7 40 7 56 11 64C16 74 40 66 50 48ZM50 48C60 28 84 20 89 30C93 40 93 56 89 64C84 74 60 66 50 48Z"/>
  ${line('M44 46C34 40 26 38 20 39M44 52C34 56 27 57 21 56M56 46C66 40 74 38 80 39M56 52C66 56 73 57 79 56', dark, 2.5)}
  <rect x="41" y="38" width="18" height="21" rx="8" fill="${dark}"/>${shine(18, 32, 4, 2)}${shine(47, 43, 3, 1.8)}`;

/** A glowing gel-pen line with a white core, like purikura booth doodles. */
const neon = (d, color) => `<g fill="none" stroke-linecap="round" stroke-linejoin="round"><path d="${d}" stroke="${color}" stroke-width="15" opacity=".25"/>
  <path d="${d}" stroke="${color}" stroke-width="9"/><path d="${d}" stroke="#fff" stroke-width="3.2"/></g>`;

const speech = (words, fill, color, size) => `
  <path fill="${fill}" d="M22 20H78C90 20 95 28 95 45C95 62 90 70 78 70H46L30 84L33 70H22C10 70 5 62 5 45C5 28 10 20 22 20Z"/>
  <text x="50" y="${45 + size * 0.35}" font-family="Liberation Sans, Arial, sans-serif" font-weight="700" font-size="${size}" fill="${color}" stroke="${color}" stroke-width="2" stroke-linejoin="round" text-anchor="middle">${words}</text>`;

// MARK: Stickers

const stickers = {
  // Hearts and bows
  heart: heart(50, 54, 3.6, '#ff6f9f') + shine(27, 33, 7, 4) + face(50, 46, { gap: 12 }),
  hearts: heart(38, 46, 2.7, '#ff8fb3') + shine(22, 31) + heart(67, 66, 2, '#e9457d') + shine(55, 55, 3.5, 2),
  heart_lilac: heart(50, 54, 3.6, '#b89cf2') + shine(27, 33, 7, 4) + twinkle(66, 42, 9, '#fff') + twinkle(50, 62, 5, '#fff'),
  bow_pink: bow('#ff9fc0', '#ee6d9b'),
  bow_red: bow('#f2566b', '#c9334c'),
  bow_blue: bow('#a8d2fb', '#6ba8e6'),

  // Animals
  bear: circle(24, 27, 14, '#b98459') + circle(76, 27, 14, '#b98459') + circle(24, 27, 7, '#f0c9a4') + circle(76, 27, 7, '#f0c9a4')
    + ellipse(50, 55, 40, 35, '#b98459') + ellipse(50, 66, 15, 11, '#f6dfc6') + ellipse(50, 61, 4.5, 3.2, ink)
    + line('M44 68Q47 72 50 68Q53 72 56 68', ink, 2) + face(50, 51, { gap: 18, smile: false }),
  bunny: ellipse(35, 25, 10, 24, '#fff4f7', 'transform="rotate(-8 35 25)"') + ellipse(65, 25, 10, 24, '#fff4f7', 'transform="rotate(8 65 25)"')
    + ellipse(35, 26, 4.5, 16, '#ffb7cb', 'transform="rotate(-8 35 26)"') + ellipse(65, 26, 4.5, 16, '#ffb7cb', 'transform="rotate(8 65 26)"')
    + ellipse(50, 66, 36, 29, '#fff4f7', 'stroke="#f3d5de" stroke-width="1.5"') + ellipse(50, 67, 3, 2.2, '#f07d9f') + face(50, 64, { gap: 15 }),
  cat: `<path fill="#f9b36b" stroke="#f9b36b" stroke-width="6" stroke-linejoin="round" d="M17 15L40 30L16 48ZM83 15L60 30L84 48Z"/><path fill="#ffd3c9" d="M21 23L34 32L21 40ZM79 23L66 32L79 40Z"/>`
    + ellipse(50, 58, 40, 32, '#f9b36b') + line('M50 28V38M41 30V36M59 30V36', '#dd8a3e', 4) + ellipse(50, 60, 3, 2.2, '#e86a86')
    + face(50, 57, { gap: 18 }) + line('M8 58L19 60M8 68L19 66M92 58L81 60M92 68L81 66', ink, 1.8),
  puppy: ellipse(50, 55, 36, 34, '#fff1dc') + ellipse(68, 46, 15, 17, '#d8a06a') + ellipse(17, 48, 11, 24, '#a86f43', 'transform="rotate(14 17 48)"')
    + ellipse(83, 48, 11, 24, '#a86f43', 'transform="rotate(-14 83 48)"') + ellipse(50, 61, 6, 4.2, ink) + `<path fill="#ff8ba7" d="M45 70H55V76A5 5 0 0 1 45 76Z"/>`
    + line('M42 68Q46 72 50 67Q54 72 58 68', ink, 2) + face(50, 51, { gap: 17, smile: false }),
  panda: circle(22, 27, 13, ink) + circle(78, 27, 13, ink) + ellipse(50, 56, 40, 34, '#fffdfd', 'stroke="#eadde2" stroke-width="1.5"')
    + ellipse(32, 53, 10, 12, ink, 'transform="rotate(28 32 53)"') + ellipse(68, 53, 10, 12, ink, 'transform="rotate(-28 68 53)"')
    + circle(34, 52, 4, '#fff') + circle(66, 52, 4, '#fff') + circle(34.5, 52.5, 2.4, ink) + circle(65.5, 52.5, 2.4, ink)
    + ellipse(50, 63, 4, 3, ink) + line('M45 68Q47.5 72 50 68Q52.5 72 55 68', ink, 2) + ellipse(22, 68, 5, 3.2, '#ff9db5') + ellipse(78, 68, 5, 3.2, '#ff9db5'),
  frog: circle(29, 29, 16, '#8fd17f') + circle(71, 29, 16, '#8fd17f') + ellipse(50, 58, 42, 31, '#8fd17f') + circle(29, 28, 10, '#fff') + circle(71, 28, 10, '#fff')
    + circle(30, 29, 6, ink) + circle(70, 29, 6, ink) + circle(28, 26, 2, '#fff') + circle(68, 26, 2, '#fff')
    + line('M36 58Q50 72 64 58', '#38663a', 3) + ellipse(20, 62, 6, 4, '#ff9db5') + ellipse(80, 62, 6, 4, '#ff9db5'),
  chick: line('M50 20Q44 10 38 13M50 20Q52 8 60 11', '#f2b62f', 4) + circle(50, 54, 36, '#ffe07a') + ellipse(15, 58, 7, 12, '#fbc94d', 'transform="rotate(25 15 58)"')
    + ellipse(85, 58, 7, 12, '#fbc94d', 'transform="rotate(-25 85 58)"') + `<path fill="#ff9a3d" stroke="#ff9a3d" stroke-width="2" stroke-linejoin="round" d="M43 55H57L50 63Z"/>` + face(50, 49, { gap: 17, smile: false }),
  penguin: ellipse(50, 52, 37, 40, '#5b6f9e') + `<path fill="#fff" d="M50 34C42 22 22 28 23 48C23 76 36 87 50 87C64 87 77 76 77 48C78 28 58 22 50 34Z"/>`
    + `<path fill="#ffa23f" d="M43 54Q50 49 57 54Q50 63 43 54Z"/>` + face(50, 48, { gap: 14, smile: false }) + ellipse(36, 91, 9, 4, '#ffa23f') + ellipse(64, 91, 9, 4, '#ffa23f'),

  // Flowers and sky
  daisy: petals(50, 50, 10, 29, 9.5, 17, '#fff') + petals(50, 50, 10, 24, 1, 8, '#eadfe6') + circle(50, 50, 17, '#ffcf4a') + face(50, 48, { gap: 7, eye: 2, cheek: '#ff9a5c' }),
  blossom: petals(50, 50, 5, 25, 18, 20, '#ffc1d6') + petals(50, 50, 5, 15, 5, 11, '#ff8fb5') + circle(50, 50, 8, '#ffe28a'),
  tulip: line('M50 52V92', '#6cba6d', 5) + `<path fill="#7ccb7d" d="M50 90C30 88 22 74 22 62C38 64 50 74 50 90ZM50 90C70 88 78 74 78 62C62 64 50 74 50 90Z"/>`
    + `<path fill="#ff86a9" d="M26 14C34 16 40 21 42 26C44 18 47 12 50 9C53 12 56 18 58 26C60 21 66 16 74 14C78 36 72 56 50 56C28 56 22 36 26 14Z"/>` + shine(33, 30, 7, 3, 75),
  clover: petals(50, 46, 4, 20, 15, 15, '#76c578', 45) + petals(50, 46, 4, 15, 3, 9, '#a8e0a4', 45) + line('M51 50Q52 74 66 88', '#5aa95f', 5),
  cloud: `<path fill="#d9edff" d="M25 76C10 76 5 65 8 55C10 47 18 43 24 45C24 29 37 20 50 24C58 18 76 22 77 40C89 39 96 48 95 58C94 69 87 76 76 76Z"/>` + face(50, 55, { gap: 13 }) + shine(37, 34, 8, 4, -30),
  rainbow: ['#ff8fa8', '#ffc077', '#ffe884', '#a5dfa0', '#9ccbf7'].map((color, i) =>
    `<path d="M${14 + i * 6} 70V62A${36 - i * 6} ${36 - i * 6} 0 0 1 ${86 - i * 6} 62V70" fill="none" stroke="${color}" stroke-width="6.5"/>`).join('')
    + [20, 80].map(x => circle(x - 9, 74, 9, '#fff') + circle(x + 9, 74, 9, '#fff') + circle(x, 69, 11, '#fff') + `<rect x="${x - 9}" y="73" width="18" height="10" fill="#fff"/>`).join(''),
  star: star(50, 53, 38, '#ffd85c') + face(50, 51, { gap: 11 }) + shine(44, 24, 3, 6, 20),
  moon: `<path fill="#ffe08a" d="M62 8C34 8 14 27 14 51C14 75 33 93 57 93C72 93 83 86 89 76C66 80 50 67 50 47C50 30 57 16 62 8Z"/>` + circle(28, 54, 2.8, ink) + circle(43, 57, 2.8, ink)
    + line('M32 63Q35 66 38 63.5', ink, 2) + ellipse(24, 62, 4, 2.6, '#ffa98c') + twinkle(74, 34, 13, '#ffc94d'),
  sparkles: twinkle(42, 54, 36, '#ffd25c') + twinkle(78, 24, 17, '#ff9fc0') + twinkle(80, 78, 13, '#a9c8ff'),
  butterfly: ellipse(28, 35, 22, 20, '#b9a2f5', 'transform="rotate(25 28 35)"') + ellipse(72, 35, 22, 20, '#b9a2f5', 'transform="rotate(-25 72 35)"')
    + ellipse(32, 68, 15, 16, '#ffaccb') + ellipse(68, 68, 15, 16, '#ffaccb') + circle(26, 34, 8, '#e4dafc') + circle(74, 34, 8, '#e4dafc') + circle(32, 69, 5, '#ffdbe8') + circle(68, 69, 5, '#ffdbe8')
    + `<rect x="45.5" y="30" width="9" height="52" rx="4.5" fill="${ink}"/>` + line('M49 31Q45 18 37 15M51 31Q55 18 63 15', ink, 2.5),
  snowflake: Array.from({ length: 6 }, (_, i) => `<g transform="rotate(${i * 60} 50 50)">${line('M50 50V10M50 26L39 16M50 26L61 16M50 39L42 32M50 39L58 32', '#7dbdf0', 5.5)}</g>`).join('') + circle(50, 50, 6, '#cfe9ff'),

  // Treats
  strawberry: `<path fill="#f8536b" d="M50 92C26 80 11 56 18 38C24 25 40 25 50 29C60 25 76 25 82 38C89 56 74 80 50 92Z"/>`
    + [[30, 42], [70, 42], [24, 55], [76, 55], [38, 76], [62, 76], [50, 84]].map(([x, y]) => ellipse(x, y, 1.6, 2.6, '#ffe3a0')).join('')
    + `<path fill="#68b96a" stroke="#68b96a" stroke-width="3" stroke-linejoin="round" d="M50 12L54 23L70 18L63 30L74 37L57 36L50 43L43 36L26 37L37 30L30 18L46 23Z"/>` + face(50, 57, { gap: 12, cheek: '#ffb0b8' }),
  cherries: line('M62 10C48 22 36 36 31 56M62 10C66 28 70 42 70 60', '#67a95f', 4) + `<path fill="#7cc678" d="M62 11C74 2 90 8 94 20C82 27 68 24 62 11Z"/>`
    + circle(29, 69, 20, '#ee4764') + circle(71, 73, 20, '#ee4764') + shine(22, 60) + shine(64, 64) + face(29, 70, { gap: 6, eye: 2 }) + face(71, 74, { gap: 6, eye: 2 }),
  peach: `<path fill="#ffb595" d="M50 27C38 18 11 26 11 54C11 78 34 91 50 91C66 91 89 78 89 54C89 26 62 18 50 27Z"/><path fill="#ff9a8b" opacity=".55" d="M50 27C62 18 89 26 89 54C89 78 66 91 50 91C74 78 72 44 50 27Z"/>`
    + `<path fill="#7cc678" d="M50 26C52 10 70 4 84 11C80 25 66 31 50 26Z"/>` + line('M50 28Q46 38 49 44', '#ee7f76', 3) + face(48, 60, { gap: 13 }) + shine(25, 43, 6, 3.5),
  boba: line('M58 26L65 5', '#ff8fb0', 7) + `<path fill="#e9c7a2" d="M22 31H78L71 87C70 92 67 94 62 94H38C33 94 30 92 29 87Z"/><path fill="#fff3e2" d="M22 31H78L76 46C65 53 58 42 48 47C38 52 32 44 24 46Z"/>`
    + `<rect x="17" y="23" width="66" height="10" rx="5" fill="#ffc4d7"/>` + [[37, 85], [48, 87], [59, 86], [42, 77], [54, 78], [64, 77]].map(([x, y]) => circle(x, y, 4.6, '#5a3a33')).join('') + face(50, 60, { gap: 10 }),
  cupcake: `<path fill="#9ad0f0" d="M21 56H79L70 89C69 93 67 94 64 94H36C33 94 31 93 30 89Z"/>` + line('M36 62L40 90M50 62V90M64 62L60 90', '#74b4dd', 3)
    + `<path fill="#ffb5cf" d="M20 62C9 60 11 45 23 45C20 33 33 29 38 32C38 22 62 22 62 32C67 29 80 33 77 45C89 45 91 60 80 62Z"/>` + circle(50, 17, 8, '#ee4764') + shine(47, 14, 2.5, 1.6)
    + [[32, 40, '#fff38f'], [66, 39, '#a6e3c0'], [44, 32, '#a9c8ff'], [57, 33, '#fff']].map(([x, y, color]) => `<rect x="${x - 3}" y="${y - 1.2}" width="6" height="2.6" rx="1.3" fill="${color}" transform="rotate(${x * 7} ${x} ${y})"/>`).join('') + face(50, 48, { gap: 12 }),
  ice_cream: `<path fill="#eab36f" stroke="#eab36f" stroke-width="4" stroke-linejoin="round" d="M28 54H72L50 94Z"/>` + line('M36 58L56 82M48 58L62 72M64 58L44 82M52 58L38 72', '#cf9148', 2)
    + circle(50, 34, 27, '#bfead2') + circle(30, 53, 7.5, '#bfead2') + circle(43, 56, 7.5, '#bfead2') + circle(57, 56, 7.5, '#bfead2') + circle(70, 53, 7.5, '#bfead2')
    + [[38, 19], [61, 17], [68, 29], [50, 14]].map(([x, y]) => ellipse(x, y, 2.6, 1.7, '#6c4a41', `transform="rotate(${x * 5} ${x} ${y})"`)).join('') + face(50, 36, { gap: 11 }),
  mushroom: `<path fill="#fff1de" d="M35 52H65C66 66 72 78 69 87C67 94 33 94 31 87C28 78 34 66 35 52Z"/><path fill="#f2606e" d="M6 52C6 26 26 9 50 9C74 9 94 26 94 52C94 61 74 62 50 62C26 62 6 61 6 52Z"/>`
    + circle(50, 27, 9, '#fff') + circle(25, 42, 7, '#fff') + circle(75, 42, 7, '#fff') + circle(50, 51, 4.5, '#fff') + face(50, 73, { gap: 8, eye: 2.4 }),

  // Things to wear
  crown: `<path fill="#ffd257" stroke="#ffd257" stroke-width="5" stroke-linejoin="round" d="M14 76L9 34L31 52L50 22L69 52L91 34L86 76Z"/><rect x="12" y="70" width="76" height="12" rx="5" fill="#f2b136"/>`
    + circle(9, 31, 6, '#ff8fb3') + circle(50, 19, 6.5, '#ff8fb3') + circle(91, 31, 6, '#ff8fb3') + heart(50, 62, 0.85, '#f2557f') + circle(29, 64, 3.6, '#8fc8f7') + circle(71, 64, 3.6, '#8fc8f7'),
  heart_glasses: line('M42 46Q50 40 58 46M8 42L2 38M92 42L98 38', '#e9457d', 5) + heart(26, 51, 2.05, '#e9457d') + heart(74, 51, 2.05, '#e9457d') + heart(26, 50.5, 1.5, '#ff9fbf') + heart(74, 50.5, 1.5, '#ff9fbf') + shine(17, 42, 4, 2.2) + shine(65, 42, 4, 2.2),
  cat_ears: line('M8 76C14 46 34 36 50 36C66 36 86 46 92 76', '#4a3540', 6) + `<path fill="#4a3540" stroke="#4a3540" stroke-width="6" stroke-linejoin="round" d="M15 54L17 17L43 37ZM85 54L83 17L57 37Z"/><path fill="#ffabc4" d="M20 47L21 26L36 38ZM80 47L79 26L64 38Z"/>`,
  bunny_ears: line('M10 88C16 66 34 58 50 58C66 58 84 66 90 88', '#ff9fc0', 6) + [-1, 1].map(s => ellipse(50 + s * 19, 33, 12, 29, '#fff6f9', `transform="rotate(${s * 12} ${50 + s * 19} 33)" stroke="#f3d5de" stroke-width="1.5"`) + ellipse(50 + s * 19, 35, 5.5, 20, '#ffb7cb', `transform="rotate(${s * 12} ${50 + s * 19} 35)"`)).join(''),
  flower_crown: line('M8 66Q50 30 92 66', '#7cc678', 5) + [[11, 64, '#ffb5cf', 0.8], [30, 51, '#ffe08a', 0.95], [50, 46, '#ff8fb0', 1.15], [70, 51, '#a8d2fb', 0.95], [89, 64, '#c9b5fa', 0.8]].map(([x, y, color, s]) =>
    petals(x, y, 5, 8 * s, 6.2 * s, 7 * s, color) + circle(x, y, 4 * s, '#fff')).join(''),

  // Neon pen doodles, drawn without the white die-cut edge
  doodle_heart: neon('M50 86C26 68 8 50 14 30C20 12 42 14 51 34C58 14 82 10 87 30C92 52 70 70 46 88', '#ff3fa4'),
  doodle_star: neon('M50 10L74 84L12 38L88 36L28 86L51 9', '#a24bff'),
  doodle_crown: neon('M14 80L8 30L32 54L50 16L68 54L92 28L86 80C62 74 38 74 13 81', '#ff3fa4'),
  doodle_sparkle: neon('M50 8C52 38 60 48 92 50C60 54 52 62 50 92C47 62 40 54 8 50C40 47 48 38 50 8Z', '#a24bff'),
  doodle_swirl: neon('M6 58C14 26 34 28 32 48C30 66 16 60 24 46C34 28 56 30 54 50C52 66 38 62 46 48C56 30 78 32 76 50C74 64 62 60 70 48C76 40 86 38 95 44', '#3fb6ff'),
  doodle_love: neon('M8 30V68H24M40 46C29 46 29 68 40 68C51 68 51 46 40 46ZM54 46L62 68L70 46M76 57H92C92 42 76 42 76 57C76 70 88 71 93 64', '#ff3fa4'),

  // Words and extras
  camera: `<path fill="#ff9fc0" d="M34 24L39 14H61L66 24H84C90 24 94 28 94 34V74C94 80 90 84 84 84H16C10 84 6 80 6 74V34C6 28 10 24 16 24Z"/><rect x="6" y="38" width="88" height="12" fill="#ffd0e0"/>`
    + circle(50, 53, 22, '#fff') + circle(50, 53, 16, '#6c5a86') + circle(50, 53, 9, '#9d8cc0') + shine(44, 46, 4, 2.6) + circle(81, 32, 3.5, '#fff38f'),
  cutie: speech('cutie', '#ffb9d0', '#fff', 29),
  xoxo: speech('xoxo', '#c9b6fb', '#fff', 31),
  bff: speech('BFF', '#9fd6f5', '#fff', 35),
  love_you: speech('love u', '#fff', '#ee5f8f', 27),
};

// MARK: App icon

/** A strip of three photos with a bow, on the standard rounded macOS tile. */
const icon = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">
  <defs>
    <linearGradient id="bg" x2="0" y2="1"><stop stop-color="#ffd3e2"/><stop offset="1" stop-color="#ff8db4"/></linearGradient>
    <clipPath id="tile"><rect x="100" y="100" width="824" height="824" rx="186"/></clipPath>
    <filter id="soft" x="-30%" y="-30%" width="160%" height="160%"><feDropShadow dy="14" stdDeviation="18" flood-color="#a52f5f" flood-opacity=".32"/></filter>
  </defs>
  <rect x="100" y="100" width="824" height="824" rx="186" fill="url(#bg)" filter="url(#soft)"/>
  <g clip-path="url(#tile)">
    ${[[205, 250, 3], [835, 330, 3.4], [215, 735, 3.8], [815, 790, 2.8]].map(([x, y, s]) => heart(x, y, s, '#fff', 'opacity=".55"')).join('')}
    <g transform="rotate(-7 512 540)" filter="url(#soft)">
      <rect x="352" y="210" width="320" height="690" rx="26" fill="#fff"/>
      ${[['#bfe3fb', 'chick'], ['#ffe6a3', 'bunny'], ['#d9cbfb', 'bear']].map(([color, name], i) => `
      <svg x="384" y="${286 + i * 196}" width="256" height="176" viewBox="0 0 256 176"><rect width="256" height="176" rx="18" fill="${color}"/>
        <svg x="52" y="20" width="152" height="152" viewBox="0 0 100 100">${stickers[name]}</svg></svg>`).join('')}
    </g>
    <g filter="url(#soft)"><svg x="352" y="92" width="270" height="270" viewBox="0 0 100 100">${bow('#f4517f', '#cf2f62')}</svg></g>
  </g></svg>`;

// MARK: Rendering

/** Adds the white die-cut edge: blur the outline, then make it solid again. */
const sticker = art => `<svg xmlns="http://www.w3.org/2000/svg" viewBox="-8 -8 116 116">
  <filter id="cut" x="-20%" y="-20%" width="140%" height="140%" color-interpolation-filters="sRGB">
    <feMorphology in="SourceAlpha" operator="dilate" radius="2.2"/><feGaussianBlur stdDeviation="2"/>
    <feComponentTransfer><feFuncA type="linear" slope="14" intercept="-2.2"/></feComponentTransfer>
    <feComposite in2="SourceAlpha" operator="over" result="edge"/>
    <feFlood flood-color="#fff"/><feComposite in2="edge" operator="in" result="white"/>
    <feMerge><feMergeNode in="white"/><feMergeNode in="SourceGraphic"/></feMerge>
  </filter><g filter="url(#cut)">${art}</g></svg>`;

const plain = art => `<svg xmlns="http://www.w3.org/2000/svg" viewBox="-8 -8 116 116">${art}</svg>`;

const browser = await chromium.launch();
const page = await browser.newPage();
async function render(svg, size, file) {
  await page.setViewportSize({ width: size, height: size });
  await page.setContent(`<style>*{margin:0}svg{display:block}body>svg{width:${size}px;height:${size}px}</style>${svg}`);
  await page.screenshot({ path: file, omitBackground: true });
}
const writeJSON = (folder, value) => writeFileSync(join(folder, 'Contents.json'), JSON.stringify(value, null, 2) + '\n');
const info = { author: 'xcode', version: 1 };

for (const [name, art] of Object.entries(stickers)) {
  const folder = join(assets, `cute_${name}.imageset`);
  mkdirSync(folder, { recursive: true });
  await render(name.startsWith('doodle_') ? plain(art) : sticker(art), 512, join(folder, `cute_${name}.png`));
  writeJSON(folder, { images: [{ filename: `cute_${name}.png`, idiom: 'universal' }], info });
}

const iconFolder = join(assets, 'AppIcon.appiconset');
mkdirSync(iconFolder, { recursive: true });
const images = [];
for (const points of [16, 32, 128, 256, 512]) {
  for (const scale of [1, 2]) {
    const filename = `icon_${points}@${scale}x.png`;
    await render(icon, points * scale, join(iconFolder, filename));
    images.push({ filename, idiom: 'mac', scale: `${scale}x`, size: `${points}x${points}` });
  }
}
writeJSON(iconFolder, { images, info });
await browser.close();
console.log(`${Object.keys(stickers).length} stickers and the app icon written.`);
