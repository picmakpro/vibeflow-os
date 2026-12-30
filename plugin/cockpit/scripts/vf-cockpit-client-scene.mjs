// vf-cockpit-client-scene — l'hélice de la page client. `scene` est écrite telle quelle dans la page (scene.toString()) : elle s'exécute dans le
// navigateur, sans import ni variable du module. Le début du projet est en bas, la suite en haut ; ce qui est fait est dense, l'avenir est dispersé.
// Elle ne lit que la liste déjà présente dans la page. Sans canevas ou en mouvement réduit, la liste s'affiche directement.
export function scene() {
  const $ = (id) => document.getElementById(id), racine = document.documentElement, toile = $('toile'), bouton = $('vue'), g = toile.getContext('2d');
  const etapes = [...document.querySelectorAll('.etape')].map((el) => ({
    el, pt: el.querySelector('.pt'), nom: el.querySelector('h2').textContent, mot: el.querySelector('.etat').textContent,
    etat: ['fait', 'cours', 'venir'].find((c) => el.classList.contains(c)),
  }));
  const N = etapes.length, calme = matchMedia('(prefers-reduced-motion: reduce)').matches;
  if (!g || !N) return;
  const COULEURS = { fait: '158,206,106', cours: '255,224,138', venir: '150,160,178', memoire: '205,216,240' };
  const grain = Object.fromEntries(Object.entries(COULEURS).map(([nom, c]) => {
    const s = document.createElement('canvas'); s.width = s.height = 64;
    const x = s.getContext('2d'), d = x.createRadialGradient(32, 32, 0, 32, 32, 32);
    d.addColorStop(0, `rgba(${c},1)`); d.addColorStop(0.18, `rgba(${c},.8)`); d.addColorStop(0.45, `rgba(${c},.18)`); d.addColorStop(1, `rgba(${c},0)`);
    x.fillStyle = d; x.fillRect(0, 0, 64, 64);
    return [nom, s];
  }));
  const borne = (x) => Math.min(1, Math.max(0, x)), doux = (x) => { const t = borne(x); return t * t * (3 - 2 * t); };
  const mele = (a, b, t) => a + (b - a) * t, hasard = () => Math.random() * 2 - 1, cloche = () => (hasard() + hasard() + hasard()) / 3;
  const uDe = (i) => (i + 0.5) / N, enCours = etapes.findIndex((e) => e.etat !== 'fait');
  const front = enCours < 0 ? 1 : etapes[enCours].etat === 'cours' ? uDe(enCours) : enCours / N;
  const etatDe = (u) => etapes[Math.min(N - 1, Math.floor(u * N))].etat;
  // la matière : deux brins, les barreaux qui les relient, un corps par étape
  const points = [];
  const poser = (u, brin, large, taille, force) => points.push({
    u, brin, taille, force, c: brin === 1 ? 'memoire' : etatDe(u), dx: cloche() * large, dy: cloche() * large, dz: cloche() * 0.14,
    fx: hasard(), fy: hasard(), t: Math.random() * 6.3,
  });
  for (let k = 0; k < 1500; k++) poser(Math.random(), k % 2, 15, 3 + Math.random() * 5, k % 2 ? 0.5 : 0.85);
  for (let j = 0; j < N * 5; j++) for (let k = 1; k < 12; k++) poser((j + 0.5) / (N * 5), k / 12, 2.5, 3, 0.4);
  const corps = etapes.map((e) => ({ ...e, grains: Array.from({ length: 190 }, () => {
    const y = hasard(), a = Math.random() * 6.3, r = Math.sqrt(1 - y * y), q = Math.random() < 0.3 ? Math.random() : 1;
    return [Math.cos(a) * r * q, y * q, Math.sin(a) * r * q, 2.5 + Math.random() * 3.5];
  }) }));

  let L = 0, H = 0, angle = 0, pli = 1, versListe = true, pousse = 1, intro = false, debut = 0, avant = 0, tire = null, bouge = 0, ecrans = [];
  const taille = () => {
    const d = Math.min(2, devicePixelRatio || 1); L = innerWidth; H = innerHeight;
    toile.width = L * d; toile.height = H * d; g.setTransform(d, 0, 0, d, 0, 0);
  };
  const cadre = () => {
    const etroit = L < 700, haut = document.querySelector('header').offsetTop + document.querySelector('header').offsetHeight + 34;
    const R = Math.min(etroit ? L * 0.15 : 150, (H - haut) * 0.28);
    return { R, cx: etroit ? R + 34 : L / 2 - 90, haut, bas: H - (etroit ? 92 : 40), lx: etroit ? 2 * R + 62 : L / 2 - 90 + R + 60 };
  };
  const tours = Math.max(1.2, Math.min(3, N / 3.2)) * Math.PI * 2;
  function place(u, brin, c) { // brin 0 : le travail ; 1 : la mémoire ; entre les deux : un barreau
    const a = u * tours + angle, b = a + 2.55;
    const x = mele(Math.cos(a), Math.cos(b), brin), z = mele(Math.sin(a), Math.sin(b), brin), s = 1 / (1 - z * 0.2);
    return { x: c.cx + x * c.R * s, y: mele(c.bas, c.haut, u), z, s };
  }
  function couper(nom, large) { // un nom tient sur deux lignes au plus ; au-delà, des points de suspension
    const lignes = [''], tient = (s) => g.measureText(s).width <= large;
    for (const mot of nom.split(' ')) {
      const essai = `${lignes.at(-1)} ${mot}`.trim();
      if (tient(essai) || !lignes.at(-1) || lignes.length === 2) lignes[lignes.length - 1] = essai; else lignes.push(mot);
    }
    return lignes.map((l) => { let s = l; while (s.length > 3 && !tient(s === l ? s : `${s}…`)) s = s.slice(0, -1); return s === l ? l : `${s.trimEnd()}…`; });
  }
  function dessiner(t) {
    const c = cadre(), e = doux(pli), visible = pousse * 1.04;
    g.clearRect(0, 0, L, H); g.globalCompositeOperation = 'lighter';
    const cibles = corps.map((k) => { const r = k.pt.getBoundingClientRect(); return { x: r.left + r.width / 2, y: r.top + r.height / 2 }; });
    const ligne = cibles[0].x, y0 = cibles[0].y, y1 = cibles[N - 1].y;
    for (const p of points) {
      if (p.u > visible) continue;
      const q = place(p.u, p.brin, c), loin = Math.max(0, p.u - front), fuite = 12 + loin * 70, onde = Math.sin(t * 0.7 + p.t) * 1.5;
      const x = q.x + p.dx * q.s + (loin ? p.fx * fuite * loin * 1.6 : 0) + onde, y = q.y + p.dy + (loin ? p.fy * fuite * loin * 1.6 : 0);
      g.globalAlpha = p.force * (0.3 + 0.7 * (q.z + p.dz + 1) / 2) * (1 - e) * (loin ? 0.6 : 1) * borne((visible - p.u) * 14);
      const w = p.taille * q.s;
      g.drawImage(grain[p.c], mele(x, ligne, e) - w / 2, mele(y, mele(y0, y1, p.u), e) - w / 2, w, w);
    }
    ecrans = [];
    corps.forEach((k, i) => {
      const u = uDe(i), ne = borne((visible - u) * 9);
      if (!ne) return;
      const q = place(u, 0, c), x = mele(q.x, cibles[i].x, e), y = mele(q.y, cibles[i].y, e), r = mele(Math.min(24, c.R * 0.24) * q.s, 9, e) * ne;
      g.globalAlpha = (k.etat === 'venir' ? 0.16 : 0.42) * ne; g.drawImage(grain[k.etat], x - r * 2.6, y - r * 2.6, r * 5.2, r * 5.2);
      const a = t * 0.4 + i, ca = Math.cos(a), sa = Math.sin(a);
      for (const [gx, gy, gz, w] of k.grains) {
        const px = gx * ca - gz * sa, pz = gx * sa + gz * ca;
        g.globalAlpha = (k.etat === 'venir' ? 0.4 : 0.9) * (0.35 + 0.65 * (pz + 1) / 2) * ne;
        g.drawImage(grain[k.etat], x + px * r - w / 2, y + gy * r - w / 2, w, w);
      }
      ecrans.push({ i, x, y: q.y });
      const vu = ne * (1 - borne(e * 3)); // les noms ne bougent pas : seule l'hélice tourne
      if (vu <= 0) return;
      g.globalCompositeOperation = 'source-over'; g.globalAlpha = vu;
      g.font = `600 ${L < 700 ? 16 : 19}px system-ui, sans-serif`; g.fillStyle = '#ececec';
      const lignes = couper(k.nom, L - c.lx - 16), y1er = q.y - 1 - (lignes.length - 1) * 10;
      lignes.forEach((l, j) => g.fillText(l, c.lx, y1er + j * 20));
      g.font = `500 ${L < 700 ? 14 : 16}px system-ui, sans-serif`; g.fillStyle = `rgb(${COULEURS[k.etat]})`;
      g.fillText(k.mot, c.lx, y1er + lignes.length * 20 - 1);
      g.globalCompositeOperation = 'lighter';
    });
    g.globalAlpha = 1;
  }
  function boucle(ms) {
    const t = ms / 1000, dt = Math.min(0.05, t - (avant || t)); avant = t;
    if (intro) { debut ||= t; pousse = doux((t - debut) / 4.2); if (t - debut > 5.8) liste(); }
    if (!tire && !calme) angle += dt * 0.28;
    pli = borne(pli + (versListe ? dt : -dt) / (calme ? 0.01 : 1.3));
    if (versListe && pli === 1) { racine.classList.remove('anime'); avant = 0; return; } // la liste est du HTML ordinaire : plus rien ne tourne
    dessiner(t);
    requestAnimationFrame(boucle);
  }
  function lancer() { if (!racine.classList.contains('anime')) { racine.classList.add('anime'); avant = 0; requestAnimationFrame(boucle); } }
  function liste(i = null) {
    intro = false; pousse = 1; versListe = true; racine.classList.remove('helice'); bouton.textContent = 'Voir en 3D';
    if (i !== null) etapes[i].el.scrollIntoView({ block: 'center' });
  }
  function helice() { scrollTo(0, 0); versListe = false; racine.classList.add('helice'); bouton.textContent = 'Voir la liste'; lancer(); }

  bouton.hidden = false;
  bouton.onclick = () => (versListe ? helice() : liste());
  addEventListener('resize', taille);
  addEventListener('keydown', (ev) => { if (ev.key === 'Escape' && !versListe) liste(); });
  const proche = (ev) => ecrans.find((k) => Math.abs(k.y - ev.clientY) < Math.min(26, (H / N) / 2) && ev.clientX > k.x - 34);
  toile.onpointerdown = (ev) => { tire = ev.clientX; bouge = 0; toile.setPointerCapture(ev.pointerId); };
  toile.onpointermove = (ev) => {
    if (tire === null) { toile.style.cursor = proche(ev) ? 'pointer' : 'grab'; return; }
    angle -= (ev.clientX - tire) * 0.008; bouge += Math.abs(ev.clientX - tire); tire = ev.clientX;
  };
  toile.onpointerup = toile.onpointercancel = (ev) => {
    const vise = bouge < 6 && ev.type === 'pointerup' ? proche(ev) : null; tire = null;
    if (vise && !versListe) liste(vise.i);
  };
  taille();
  if (calme) liste(); else { pli = 0; pousse = 0; intro = true; helice(); }
}
