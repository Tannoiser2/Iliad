// Il telefono del giocatore di Iliad: entra nella stanza con il QR code, vede la sua mano e gioca toccando le carte.
// Il tavolo completo resta sullo schermo grande (TV, iPad o computer); qui c'è una versione leggera, senza Godot.
import { creaRete, RADICE, unisci } from './rete.js';

const q = new URLSearchParams(location.search);
const app = document.getElementById('app');
const NOMI = { o1: 'Opliti 1', o2: 'Opliti 2', o3: 'Opliti 3', o4: 'Opliti 4', ar: 'Arcieri', ca: 'Carro', el: 'Elefante', ba: 'Balista',
  ct: 'Catapulta', pa: 'Palizzata', cv: 'Cavallo di Troia' };
const EROI = { 1: 'Patroclo', 2: 'Menelao', 3: 'Ulisse', 4: 'Aiace', 5: 'Achille', 6: 'Nestore' };
const COLORI = ['#d9a441', '#5c9bd6', '#d65c4a', '#6fbf73', '#b07cd8', '#e58c3a'];

let rete = null;
let uid = '';
let codice = (q.get('s') || '').toUpperCase().slice(0, 4);
let nome = '';
try { nome = localStorage.getItem('iliad_nome') || ''; } catch (e) { /* ok */ }
let stato = null;      // ultimo stato arrivato dal tavolo
let dentro = false;
let inviata = -1;      // numero dello stato a cui ho già risposto
let errore = '';
let scelta = null;     // { tipo: 'mano', c } | { tipo: 'tavolo', id } | { tipo: 'passa' }
let via = [];          // carte segnate per lo scarto (posizioni nella mano)

function el(tag, attr, figli) {
  const e = document.createElement(tag);
  for (const [k, v] of Object.entries(attr || {})) {
    if (k === 'testo') e.textContent = v;
    else if (k === 'tocca') e.addEventListener('click', v);
    else if (k === 'classe') e.className = v;
    else if (k === 'spento') { if (v) e.disabled = true; }
    else e.setAttribute(k, v);
  }
  for (const f of figli || []) if (f) e.appendChild(f);
  return e;
}
function carta(n, classe, tocca) {
  const a = { src: `img/carte/${n}.webp`, alt: NOMI[n] || n };
  if (classe) a.classe = classe;
  if (tocca) a.tocca = tocca;
  return el('img', a);
}

async function entra() {
  errore = '';
  try {
    if (!rete) { rete = creaRete(); uid = await rete.init(); }
    const h = await rete.get(`${RADICE}/${codice}/host`);
    if (!h) { errore = 'La stanza ' + codice + ' non esiste. Controlla il codice sullo schermo grande.'; disegna(); return; }
    try { localStorage.setItem('iliad_nome', nome); } catch (e) { /* ok */ }
    await rete.set(`${RADICE}/${codice}/seats/${uid}`, { uid, name: nome.slice(0, 16) || 'Giocatore' });
    dentro = true;
    rete.on(`${RADICE}/${codice}/game`, (v) => {
      const j = unisci(v);
      if (!j) return;
      let nuovo = null;
      try { nuovo = JSON.parse(j); } catch (e) { return; }
      if (!stato || stato.n !== nuovo.n) { scelta = null; via = []; }
      stato = nuovo;
      disegna();
    });
  } catch (e) {
    errore = 'Non riesco a collegarmi: ' + (e?.message || e);
  }
  disegna();
}

function manda(m) {
  if (!stato || inviata === stato.n) return;
  const n = stato.n;
  inviata = n;
  scelta = null;
  rete.push(`${RADICE}/${codice}/acts`, { s: uid, k: 'a', v: JSON.stringify({ n, id: stato.s.id, m }) });
  disegna();
  // se il tavolo non risponde (rete caduta, mossa arrivata tardi) dopo un po' si può riprovare
  setTimeout(() => { if (stato && stato.n === n && inviata === n) { inviata = -1; disegna(); } }, 12000);
}

function forzaGruppo(g) {
  const val = (c) => (c[0] === 'o' ? Number(c[1]) : c === 'ar' ? 1 : c === 'ca' ? 3 : 0);
  if (g.k === 'fa') return g.c.reduce((t, c) => t + val(c), 0) * g.c.length;
  if (g.k === 'el') return g.c.reduce((t, c) => t + val(c) * 2, 0);
  return val(g.k);
}
function descrivi(g) {
  if (g.k === 'fa') return g.c.length > 1 ? 'falange ' + g.c.map((c) => c[1]).join('-') : NOMI[g.c[0]];
  if (g.k === 'el') return 'elefante';
  if (g.k === 'cv') return 'cavallo di Troia';
  return NOMI[g.k];
}

// Le carte di un giocatore sul tavolo. opzioni: { mio, tocca(g), stato(g) }
function gruppi(i, op = {}) {
  const s = stato.s;
  const g = s.g[i];
  const box = el('div', { classe: 'gruppi' + (op.mio ? ' grandi' : '') });
  if (g.eroe > 0) box.appendChild(el('div', { classe: 'gruppo' }, [carta('eroe' + g.eroe)]));
  for (const t of g.tavolo) {
    const st = op.stato ? op.stato(t) : '';
    const d = el('div', { classe: 'gruppo ' + st });
    if (st && op.tocca) d.addEventListener('click', () => op.tocca(t));
    if (t.k === 'fa') for (const c of t.c) d.appendChild(carta(c));
    else {
      d.appendChild(carta(t.k));
      for (const c of t.c) d.appendChild(carta(t.k === 'cv' && !op.mio ? 'dorso_esercito' : c));
    }
    if (t.k === 'fa' && t.c.length > 1) d.appendChild(el('span', { classe: 'v', testo: String(forzaGruppo(t)) }));
    box.appendChild(d);
  }
  if (!box.children.length) box.appendChild(el('div', { classe: 'piccolo', testo: 'nessuna carta sul tavolo' }));
  return box;
}

function disegna() {
  app.innerHTML = '';
  app.appendChild(el('div', { classe: 'greca' }));
  if (!dentro) {
    app.appendChild(el('h1', { testo: 'Iliad' }));
    app.appendChild(el('div', { classe: 'sotto', testo: "L'assedio di Troia" }));
    const box = el('div', { classe: 'box' });
    box.appendChild(el('div', { classe: 'titolo', testo: 'Il tuo nome' }));
    const inN = el('input', { type: 'text', maxlength: '16', value: nome, placeholder: 'Nome' });
    inN.addEventListener('input', () => { nome = inN.value; });
    box.appendChild(inN);
    box.appendChild(el('div', { classe: 'titolo', testo: 'Codice della stanza' }));
    const inC = el('input', { type: 'text', maxlength: '4', value: codice, placeholder: 'ABCD', autocapitalize: 'characters' });
    inC.addEventListener('input', () => { codice = inC.value.toUpperCase(); });
    box.appendChild(inC);
    box.appendChild(el('button', { classe: 'chiaro', testo: 'Entra', tocca: () => { if (codice.length === 4) entra(); } }));
    if (errore) box.appendChild(el('div', { classe: 'errore', testo: errore }));
    app.appendChild(box);
    return;
  }
  if (!stato || stato.sala || !stato.s) {
    app.appendChild(el('h1', { testo: 'Iliad' }));
    app.appendChild(el('div', { classe: 'box' }, [
      el('div', { classe: 'titolo', testo: 'Sei nella stanza ' + codice }),
      el('div', { classe: 'piccolo', testo: 'La partita comincia quando chi ospita dà il via sullo schermo grande.' }),
    ]));
    return;
  }
  const s = stato.s;
  const io = stato.posti ? stato.posti[uid] : undefined;
  const tipo = s.spareggio && s.spareggio.length ? 'spareggio (Gorgone)' : s.oracolo === 'gorgone' ? 'Gorgone' : s.np > 2 ? 'Thanatos -' + s.oracolo.slice(-1) : 'in due';
  app.appendChild(el('div', { classe: 'sotto', testo: `Assedio ${s.assedio}: ${tipo}` }));
  if (io === undefined || io === null) {
    app.appendChild(el('div', { classe: 'box', testo: 'I posti sono tutti occupati: da qui puoi solo guardare.' }));
  }
  const mosse = stato.mosse || [];
  const tocca = io !== undefined && stato.att === io && s.fase !== 'fine';
  const attesa = inviata === stato.n;

  if (s.fase === 'fine') {
    const v = (s.vincitori || []).map((i) => s.g[i].nome).join(' e ');
    const hoVinto = (s.vincitori || []).includes(io);
    app.appendChild(el('div', { classe: 'box mio' }, [
      el('div', { classe: 'titolo oro', testo: hoVinto ? 'Troia è caduta: hai vinto!' : 'Troia è caduta: vince ' + v }),
    ]));
  }

  // ------------------------------------------------ la mia parte
  if (io !== undefined && io !== null) {
    const g = s.g[io];
    app.appendChild(el('div', { classe: 'riga' }, [
      el('div', { classe: 'dato', testo: 'punti' }, [el('b', { testo: String(stato.pv[io]) })]),
      el('div', { classe: 'dato', testo: 'armata' }, [el('b', { testo: String(stato.f[io]) })]),
      el('div', { classe: 'dato', testo: 'traguardo' }, [el('b', { testo: String(s.obiettivo) })]),
    ]));
    const box = el('div', { classe: 'box' + (tocca ? ' mio' : '') });
    if (attesa) box.appendChild(el('div', { classe: 'titolo', testo: 'Mossa inviata...' }));
    else if (tocca && s.fase === 'premi') {
      box.appendChild(el('div', { classe: 'titolo oro', testo: 'Tocca la carta Vittoria che vuoi prendere' }));
      const pr = el('div', { classe: 'premi' });
      s.premi.forEach((c, k) => pr.appendChild(carta(c, 'ok', () => manda({ a: 'premio', i: k }))));
      box.appendChild(pr);
    } else if (tocca && s.fase === 'scarto') {
      box.appendChild(el('div', { classe: 'titolo oro', testo: `Hai troppe carte: tocca quelle da scartare (${stato.ds})` }));
    } else if (tocca) {
      box.appendChild(el('div', { classe: 'titolo oro', testo: 'Tocca a te' }));
      box.appendChild(el('div', { classe: 'piccolo', testo: 'Tocca una carta della mano per schierarla, o una tua carta sul tavolo per attaccare.' }));
    } else if (s.fase !== 'fine') {
      box.appendChild(el('div', { classe: 'titolo', testo: stato.att >= 0 ? 'Tocca a ' + s.g[stato.att].nome : '' }));
    }
    app.appendChild(box);

    // scelte per la carta toccata
    if (tocca && !attesa && s.fase === 'assedio' && scelta) {
      const sb = el('div', { classe: 'box mio' });
      let lista = [];
      if (scelta.tipo === 'mano') {
        sb.appendChild(el('div', { classe: 'titolo', testo: NOMI[scelta.c] + ': che cosa fai?' }));
        lista = mosse.filter((m) => (m.a === 'gioca' && m.c === scelta.c) || (m.a === 'attacca' && m.da < 0 && scelta.c === 'ca'));
      } else if (scelta.tipo === 'tavolo') {
        sb.appendChild(el('div', { classe: 'titolo', testo: 'Chi attacchi?' }));
        lista = mosse.filter((m) => m.a === 'attacca' && m.da === scelta.id);
      } else if (scelta.tipo === 'passa') {
        sb.appendChild(el('div', { classe: 'titolo', testo: s.oracolo === 'gorgone' ? "Abbandoni l'assedio e scarti la tua armata?" : s.np === 2 ? 'Passi il turno?' : 'Passi? Non giocherai più in questo assedio.' }));
        sb.appendChild(el('button', { classe: 'rosso', testo: 'Sì, passo', tocca: () => manda({ a: 'passa' }) }));
      }
      for (const m of lista) {
        let t = '';
        if (m.a === 'gioca') {
          if (m.su === 0) t = 'Schiera sul tavolo, da sola';
          else {
            const gr = g.tavolo.find((x) => x.id === m.su);
            t = gr.k === 'fa' ? 'Aggiungi alla ' + (gr.c.length > 1 ? descrivi(gr) : 'falange con ' + NOMI[gr.c[0]]) : gr.k === 'el' ? "Fai salire sull'elefante (vale doppio)" : 'Nascondi nel cavallo di Troia';
          }
        } else {
          const gr = s.g[m.b].tavolo.find((x) => x.id === m.su);
          let cosa = descrivi(gr);
          if (gr.k === 'fa' && gr.c.length > 1) cosa = (m.alto ? 'il più forte' : 'il più debole') + ' della ' + cosa + ' (' + NOMI[m.alto ? gr.c[0] : gr.c[gr.c.length - 1]] + ')';
          t = `Elimina ${cosa} di ${s.g[m.b].nome}`;
        }
        sb.appendChild(el('button', { classe: m.a === 'attacca' ? 'rosso' : 'chiaro', testo: t, tocca: () => manda(m) }));
      }
      sb.appendChild(el('button', { testo: 'Annulla', tocca: () => { scelta = null; disegna(); } }));
      app.appendChild(sb);
    }

    // la mano
    app.appendChild(el('h2', { testo: `La tua mano (${g.mano.length})` }));
    const mano = el('div', { classe: 'mano' });
    const giocabili = new Set();
    for (const m of mosse) { if (m.a === 'gioca') giocabili.add(m.c); if (m.a === 'attacca' && m.da < 0) giocabili.add('ca'); }
    g.mano.forEach((c, k) => {
      if (tocca && !attesa && s.fase === 'scarto') {
        mano.appendChild(carta(c, via.includes(k) ? 'via' : 'ok', () => {
          if (via.includes(k)) via = via.filter((x) => x !== k); else if (via.length < stato.ds) via.push(k);
          disegna();
        }));
      } else if (tocca && !attesa && s.fase === 'assedio' && giocabili.has(c)) {
        const sc = scelta && scelta.tipo === 'mano' && scelta.c === c;
        mano.appendChild(carta(c, sc ? 'scelta' : 'ok', () => { scelta = { tipo: 'mano', c }; disegna(); window.scrollTo(0, 0); }));
      } else mano.appendChild(carta(c, tocca && s.fase === 'assedio' ? 'spenta' : ''));
    });
    app.appendChild(mano);
    if (tocca && !attesa && s.fase === 'scarto') {
      app.appendChild(el('button', { classe: 'chiaro', testo: stato.ds === 1 ? 'Scarta 1 carta' : `Scarta ${stato.ds} carte`, spento: via.length !== stato.ds, tocca: () => manda({ a: 'scarta', c: via.map((k) => g.mano[k]) }) }));
    }
    if (tocca && !attesa && s.fase === 'assedio') {
      let t = 'Passa';
      if (s.oracolo === 'gorgone') t = "Abbandona l'assedio";
      else if (s.np > 2 && s.eroi.length) { const e = Math.max(...s.eroi); t = `Passa e chiama ${EROI[e]} (+${e})`; }
      app.appendChild(el('button', { testo: t, tocca: () => { scelta = { tipo: 'passa' }; disegna(); window.scrollTo(0, 0); } }));
    }

    // il mio tavolo
    app.appendChild(el('h2', { testo: 'La tua armata' + (g.passato ? ' (hai passato)' : '') }));
    const attaccanti = new Set(mosse.filter((m) => m.a === 'attacca' && m.da >= 0).map((m) => m.da));
    app.appendChild(el('div', { classe: 'box' }, [gruppi(io, {
      mio: true,
      stato: (t) => (tocca && !attesa && attaccanti.has(t.id) ? (scelta && scelta.tipo === 'tavolo' && scelta.id === t.id ? 'scelta' : 'ok') : ''),
      tocca: (t) => { scelta = { tipo: 'tavolo', id: t.id }; disegna(); window.scrollTo(0, 0); },
    })]));
  }

  // ------------------------------------------------ in palio
  app.appendChild(el('h2', { testo: 'In palio' }));
  const pal = el('div', { classe: 'premi' });
  if (s.oracolo) pal.appendChild(carta(s.oracolo));
  for (const c of s.premi) pal.appendChild(carta(c));
  app.appendChild(el('div', { classe: 'box' }, [pal]));

  // ------------------------------------------------ gli altri
  app.appendChild(el('h2', { testo: 'Gli altri' }));
  for (let k = 1; k <= s.np; k++) {
    const i = ((io ?? -1) + k + s.np) % s.np;
    if (i === io) continue;
    const g = s.g[i];
    const b = el('div', { classe: 'box' + (stato.att === i && s.fase !== 'fine' ? ' mio' : '') });
    const riga = el('div', { classe: 'riga' });
    const pt = el('span', { classe: 'punto' });
    pt.style.background = COLORI[i];
    riga.appendChild(el('span', { classe: 'nome' }, [pt, document.createTextNode(g.nome)]));
    riga.appendChild(el('span', { classe: 'oro', testo: `${stato.pv[i]} PV` }));
    riga.appendChild(el('span', { testo: `armata ${stato.f[i]}` }));
    riga.appendChild(el('span', { classe: 'piccolo', testo: `${g.mano.length} carte in mano` }));
    if (g.passato) riga.appendChild(el('span', { classe: 'passato', testo: 'ha passato' }));
    b.appendChild(riga);
    const vt = el('div', { classe: 'vitt' });
    for (const [n, chi] of [['agamennone', s.agamennone], ['atena', s.atena], ['poseidone', s.poseidone]]) if (chi === i) vt.appendChild(el('img', { src: `img/segnalini/${n}.webp`, alt: n }));
    for (const c of g.vittorie) vt.appendChild(carta(c));
    for (const v of g.thanatos) vt.appendChild(carta('thanatos' + v));
    if (vt.children.length) b.appendChild(vt);
    b.appendChild(gruppi(i));
    app.appendChild(b);
  }

  // ------------------------------------------------ diario
  app.appendChild(el('h2', { testo: 'Diario' }));
  const di = el('div', { classe: 'box diario' });
  for (const r of (s.diario || []).slice(-8)) di.appendChild(el('div', { testo: r }));
  app.appendChild(di);
}

disegna();
if (codice && nome) entra();
