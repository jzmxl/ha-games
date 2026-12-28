'use strict';
/* Drawings used by the page and the app. Paths use only M, L, C and Z, on a 100 by 100 square. */
(() => {
const O = (x, y, r) => { const k = r * 0.5523, f = v => Math.round(v * 100) / 100; return `M${f(x - r)} ${f(y)} C${f(x - r)} ${f(y - k)} ${f(x - k)} ${f(y - r)} ${f(x)} ${f(y - r)} C${f(x + k)} ${f(y - r)} ${f(x + r)} ${f(y - k)} ${f(x + r)} ${f(y)} C${f(x + r)} ${f(y + k)} ${f(x + k)} ${f(y + r)} ${f(x)} ${f(y + r)} C${f(x - k)} ${f(y + r)} ${f(x - r)} ${f(y + k)} ${f(x - r)} ${f(y)} Z`; };
const FOOT = 'M22 88 L78 88 L78 81 C78 77 74 74 70 74 L30 74 C26 74 22 77 22 81 Z';
A.art = {
  /* [shape, details drawn on top] */
  chess: {
    p: [`M42 44 L58 44 C58 57 65 65 68 74 L32 74 C35 65 42 57 42 44 Z ${O(50, 34, 14)} ${FOOT}`, ''],
    r: [`M27 20 L38 20 L38 28 L45 28 L45 20 L55 20 L55 28 L62 28 L62 20 L73 20 L73 38 L64 45 L67 74 L33 74 L36 45 L27 38 Z ${FOOT}`, 'M37 47 L63 47 M35 67 L65 67'],
    n: [`M33 74 C32 58 50 55 50 45 C44 50 37 51 31 55 L21 47 C26 36 30 26 41 21 L43 10 L52 18 C70 23 77 41 73 74 Z ${FOOT}`, `${O(43, 32, 1.6)} M57 28 C65 36 67 48 66 62`],
    b: [`M50 21 C66 33 68 47 59 58 L65 74 L35 74 L41 58 C32 47 34 33 50 21 Z ${O(50, 15, 6)} ${FOOT}`, 'M50 32 L50 48 M42 40 L58 40 M41 59 L59 59'],
    q: [`M21 28 L35 50 L37 22 L50 47 L63 22 L65 50 L79 28 L70 74 L30 74 Z ${O(20, 25, 5)} ${O(37, 19, 5)} ${O(63, 19, 5)} ${O(80, 25, 5)} ${FOOT}`, 'M31 64 L69 64'],
    k: [`M45 6 L55 6 L55 13 L62 13 L62 22 L55 22 L55 32 L45 32 L45 22 L38 22 L38 13 L45 13 Z M50 36 C59 26 81 28 79 45 C78 55 69 62 69 74 L31 74 C31 62 22 55 21 45 C19 28 41 26 50 36 Z ${FOOT}`, 'M50 38 L50 62 M33 65 L67 65'],
  },
  crown: 'M0 14 L25 46 L50 0 L75 46 L100 14 L88 100 L12 100 Z',
  /* colour symbols for the cards, so nobody has to rely on colour alone */
  mark: ['M50 8 L92 50 L50 92 L8 50 Z', O(50, 50, 40), 'M50 10 L93 86 L7 86 Z', 'M14 14 L86 14 L86 86 L14 86 Z'],
};
})();
