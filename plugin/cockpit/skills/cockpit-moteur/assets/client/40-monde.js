// 40-monde.js — le projet dans la scène : astres, caméra et disposition à plat.
function charger(donnees) {
  $("etiquettes").textContent = "";
  monde = new THREE.Group();
  scene.add(monde);
  M = construire(donnees.etapes);
  for (const j of M.jalons) {
    j.teinte = teinte(M.jalons.length === 1 ? 0.5 : j.ji / (M.jalons.length - 1));
    j.couleur = `#${j.teinte.getHexString()}`;
  }
  for (const p of M.phases) p.teinte = p.jalon.teinte;
  M.finies = M.jalons.filter((j) => j.etat === "fait").length;
  brins = creerBrins();
  const serre = borne(M.pas / 1.75, 0.6, 1.1); // beaucoup d'astres : des astres plus petits
  for (const p of M.phases) {
    p.rayon = (0.72 + Math.min(p.total, 5) * 0.1) * serre;
    p.u = M.u(p.y);
    p.corps = corps(p.rayon, 1500, {
      couleur: p.teinte,
      couleurFlux: p.teinte,
      flux: 0.12,
      couronne: 0.5,
      agitation: p.st === "active" ? 0.9 : 0.2,
      halo: 0.08 + 0.16 * p.plein,
      alpha: 0.5,
      taille: 0.95,
      plein: p.plein,
    });
    p.posH = polaire(p.y, p.theta, RAYON, new THREE.Vector3());
    p.posM = polaire(p.y, p.theta + BRIN2, RAYON, new THREE.Vector3());
    p.posP = new THREE.Vector3();
    p.cibleP = null;
    p.pos = p.posH.clone();
    p.mem = p.posM.clone();
    p.eclat = 1;
    p.montre = 0;
    p.noeud = corps(0.42 * serre, 420, {
      couleur: p.teinte.clone().lerp(new THREE.Color(0xe8efff), 0.6),
      flux: 0.1,
      couronne: 0.4,
      agitation: 0.15,
      halo: 0.14,
      alpha: 0.32,
    });
    monde.add(p.corps, p.noeud);
  }
  barreaux = lignes(M.phases.length * 2);
  creerPlans();
  cercle = new THREE.LineLoop(
    new THREE.BufferGeometry().setFromPoints(Array.from({ length: 128 }, (_, i) => polaire(0, (i / 128) * 6.2832, RAYON + 2.6, new THREE.Vector3()))),
    new THREE.LineBasicMaterial({ color: 0xffffff, transparent: true, opacity: 0, depthWrite: false }),
  );
  cercle.position.y = M.jour.y;
  monde.add(barreaux, cercle);
  for (const j of M.jalons)
    j.etiq = etiquette(
      "jalon",
      j.couleur,
      `<span class="nom">${esc(j.titre)}</span><span class="etat">${MOTS[j.etat]}</span><span class="texte">${esc(j.texte)}</span>`,
      () => aller(j),
    );
  etiqJour = etiquette("jour", null, `<span class="nom">Aujourd'hui</span><span class="etat">${esc(M.jour.jalon.titre)}</span>`, () =>
    aller(M.jour.jalon),
  );
  sol.position.y = M.bas - 1.5;
  for (const e of etoiles) e.position.y = M.haut / 2;
  $("rail").innerHTML = [...M.jalons]
    .reverse()
    .map(
      (j) => `<button class="j" data-j="${j.ji}" style="--c:${j.couleur}"><span>${esc(j.titre)}</span><span class="n">${MOTS[j.etat]}</span>
    <span class="cases">${j.phases.map((p) => `<i style="--p:${Math.round(p.plein * 100)}%"></i>`).join("")}</span></button>`,
    )
    .join("");
  $("sous-total").textContent = `Mis à jour le ${depart.jour}`;
  compteur(M.finies);
  panneaux();
  tailler();
  if (reduit) Object.assign(cam, but);
  else {
    etat.croit = 0;
    etat.mode = "rejouer";
    $("b-rejouer").textContent = "Passer";
    Object.assign(cam, but, { y: 5, d: distVue() * 0.62 });
  }
}

// ---------------------------------------------------------------- Caméra : un pied (hauteur, distance, tour, élévation), amorti
const DIST_PLAT = 90,
  COLONNE = 370,
  bas = () => (etat.visite >= 0 ? 180 : 96); // bas : la place des commandes
let L = innerWidth,
  H = innerHeight;
const etroit = () => L <= 820,
  span = () => M.haut + M.depasse - M.bas + 3; // la vue de départ montre tout, au-dessus de la barre
const yVue = () => (M.haut + M.depasse + M.bas - 3) / 2 - (bas() / 2) * (span() / (H - bas()));
const distVue = () => Math.max((span() / 2 / TAN) * (H / (H - bas())), (RAYON + 5) / (TAN * Math.min(1, (L - (etroit() ? 0 : 560)) / H)));
const cam = { y: 20, d: 80, az: 0.9, el: 0.1, dx: 0, dy: 0 },
  but = { ...cam };
const proche = (a, ref) => a + Math.round((ref - a) / (Math.PI * 2)) * Math.PI * 2;
function viser() {
  const j = etat.choix;
  if (!j) Object.assign(but, { y: yVue(), d: distVue(), el: 0.1 });
  else
    Object.assign(but, {
      y: j.yMil,
      d: borne(24 + (j.phases.at(-1).y - j.phases[0].y) * 1.8, 26, distVue()),
      el: 0.14,
      az: proche(M.angle(j.yMil) + 0.25, but.az),
    });
}

// ---------------------------------------------------------------- À plat : une grille d'étapes, lue de gauche à droite puis de haut en bas
const plan = { k: 1 };
function disposer() {
  const k = (plan.k = (2 * TAN * DIST_PLAT) / H),
    marge = etroit() ? 18 : 40,
    n = M.jalons.length,
    cols = etroit() ? 1 : Math.min(4, n <= 4 ? n : Math.ceil(n / Math.ceil(n / 4)));
  const large = (L - marge * 2) / cols,
    tete = 190,
    haut = (H - tete - bas()) / Math.ceil(n / cols);
  M.jalons.forEach((j, i) => {
    j.px = marge + (i % cols) * large;
    j.py = tete + Math.floor(i / cols) * haut;
    const ecart = Math.min(46, (large - 70) / Math.max(1, j.phases.length - 1));
    j.phases.forEach((p, q) => p.posP.set((j.px + 10 + q * ecart - L / 2) * k, M.haut / 2 - (j.py + 10 - H / 2) * k, 0));
  });
  const { ys, ref, aP, parBrin, nb } = brins;
  for (let i = 0; i < nb; i++) {
    // chaque grain du brin se range entre deux astres voisins de la même étape
    const y = ys[i],
      p = M.phases[ref[i]],
      s = M.phases[ref[i] + 1],
      lien = s && s.jalon === p.jalon && y >= 0 && i < parBrin,
      t = lien ? borne((y - p.y) / (s.y - p.y)) : 0;
    aP[i * 3] = p.posP.x + (lien ? (s.posP.x - p.posP.x) * t : 0);
    aP[i * 3 + 1] = p.posP.y + (Math.random() - 0.5) * 0.06;
    aP[i * 3 + 2] = lien ? 0.16 : 0;
  }
  brins.attribut.needsUpdate = true;
  document.body.style.setProperty("--l", `${large - 40}px`);
}
