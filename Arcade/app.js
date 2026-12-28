'use strict';
/* Joins the shared game code to the iPhone app. `native` holds the functions the app provides. */
(() => {
const N = globalThis.native, J = JSON.stringify, calls = {}; let n = 0, m = null;
const host = {
  changed() { if (m) N.changed(); }, fx(name) { N.fx(String(name)); }, toast(t) { N.toast(String(t)); },
  after(ms, f) { const i = ++n; calls[i] = f; N.after(+ms || 0, i); }, think(k, g, lv, o, done) { const i = ++n; calls[i] = done; N.think(J([k, g, lv, o]), i); },
  store(k) { const v = N.store(k); return v === '' ? null : v; }, keep(k, v) { N.keep(k, v === null ? '' : String(v)); },
  dial(path, code, fresh, cb) { const i = ++n; calls[i] = cb; N.dial(path, code, !!fresh, i); return { send(t) { N.send(i, t); }, close() { delete calls[i]; N.hang(i); } }; },
};
const once = i => { const f = calls[i]; delete calls[i]; return f; };
A.app = {
  begin(cfg) { m = new A.Match(host, JSON.parse(cfg)); }, act(name, args) { return !!m[name](...JSON.parse(args)); }, snap: () => J(m.snap()), replay: () => J(m.replay()),
  fire(i) { const f = once(i); if (f) f(); }, thought(i, v) { const f = once(i); if (f) f(JSON.parse(v)); }, text(i, t) { const c = calls[i]; if (c) c.text(t); }, closed(i, code) { const c = once(i); if (c) c.closed(code); },
  about: () => J(A.about()), art: () => J(A.art), opts: (k, o) => J(A.opts(k, JSON.parse(o))), think: q => { const [k, g, lv, o] = JSON.parse(q), v = A.think(k, g, lv, o); return J(v === undefined ? null : v); },
  deal: o => J(A.rules.sea.deal(JSON.parse(o), Math.random)), good: (f, o) => !!A.rules.sea.good(JSON.parse(f), JSON.parse(o)),
  /* which ships are somewhere they can't be */
  bad(f, o) { const R = A.rules.sea; f = JSON.parse(f); o = JSON.parse(o); const S = R.sizes(o), C = f.map((x, i) => R.cells(x, S[i])); return J(C.map((c, i) => !c || C.some((e, j) => j !== i && (!e || c.some(p => e.some(q => { const x = Math.abs(p % 10 - q % 10), y = Math.abs((p / 10 | 0) - (q / 10 | 0)); return o.gap ? x < 2 && y < 2 : p === q; })))))); },
  spot: (n, ring) => J(A.rules.darts.spot(n, ring)),
  /* plays a turn by itself, for the build's own checks */
  auto() { if (!m || !m.M || !m.mine) return false; const s = m.snap(); return !!m.move(s.setting ? m.R.first(m.g, m.actor, m.M.o, Math.random) : m.R.bot(m.g, m.R.levels[0] || '', m.M.o, Math.random)); },
};
})();
