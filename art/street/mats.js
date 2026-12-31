/* Materials shared by all layers. kind picks the weathering in trace.js; numbers tune it. */
module.exports = g => { const m = (n, o) => g.mat(n, o);
  m('paint', { kind: 'paint', spec: .12, gloss: 30 }); m('flat', { kind: 'flat' }); m('metal', { kind: 'paint', spec: .5, gloss: 40, sheen: .12 }); m('chrome', { kind: 'flat', spec: 1, gloss: 90, sheen: .5 });
  m('skin', { kind: 'skin', wrap: .22, spec: .10, gloss: 18 }); m('hair', { kind: 'flat', spec: .10, gloss: 12 }); m('cloth', { kind: 'cloth', wrap: .1 }); m('gauze', { kind: 'cloth', wrap: .15, trans: .25, shadow: .15 }); m('shoe', { kind: 'flat', spec: .3, gloss: 25 });
  m('wood', { kind: 'wood', spec: .05 }); m('woodv', { kind: 'wood', v: 1, spec: .05 }); m('concrete', { kind: 'concrete', grime: .5 }); m('conc0', { kind: 'concrete' }); m('pole', { kind: 'bark' }); m('bark', { kind: 'bark' }); m('stone', { kind: 'stone', grime: .55 });
  m('asphalt', { kind: 'asphalt', base: -8 }); m('pave', { kind: 'pave' }); m('kerb', { kind: 'concrete', grime: .8, base: -8 }); m('canvas', { kind: 'canvas', trans: .45, shadow: .12 }); m('nylon', { kind: 'canvas', trans: .5, shadow: .2 });
  m('roof', { kind: 'roof', spec: .3, gloss: 20, sheen: .05 }); m('leaf', { kind: 'leaf', trans: .55, shadow: .3, spec: .1, gloss: 14 }); m('petal', { kind: 'leaf', trans: .6, shadow: .45 }); m('dark', { kind: 'flat' });
  m('plasterin', { kind: 'paint' }); m('screen', { kind: 'flat', emit: [.5, 1.3], spec: .3, gloss: 40 }); m('ember', { kind: 'bark', emit: [.7, 3] });
  for (const n of ['p-hair', 'p-dress', 'p-phone', 'p-food', 'cover', 'goods']) if (g.tex && g.tex[n] !== undefined) m(n, { kind: 'tex', tex: g.tex[n], spec: .08, gloss: 30 });
  m('glass', { kind: 'glass', refl: .045, dust: .025, shadow: .85 }); m('jarglass', { kind: 'glass', refl: .1, shadow: .8 }); m('clay', { kind: 'paint', spec: .35, gloss: 25 }); m('fruit', { kind: 'flat', spec: .35, gloss: 30 }); m('bread', { kind: 'cloth', spec: .06 });
  m('bulb', { kind: 'flat', emit: [1.6, 9], shadow: 1 }); m('tube', { kind: 'flat', emit: [1.2, 5], shadow: 1 }); m('street', { kind: 'flat', emit: [.25, 14], shadow: 1 }); };
