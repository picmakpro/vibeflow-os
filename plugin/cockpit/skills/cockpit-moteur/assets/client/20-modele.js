// 20-modele.js — la géométrie : des étapes et leurs astres vers une double hélice. Ni Three.js ni DOM.
const RAYON = 11,
  BRIN2 = 2.55,
  ECART = 0.8,
  PAR_TOUR = 8.3,
  HAUTEUR_TOUR = 16.4;
const borne = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
const doux = (x) => {
  const t = borne(x);
  return t * t * (3 - 2 * t);
};

// etapes : [{ titre, texte, etat, astres: [{ st, faits }] }] ; `faits` va de 0 à QUARTS
const QUARTS = 4;
function construire(etapes) {
  const phases = [];
  const jalons = etapes.map((e, ji) => {
    const jalon = { ...e, ji, phases: [] };
    for (const a of e.astres) {
      const p = { ...a, jalon, i: phases.length, total: QUARTS, plein: a.faits / QUARTS };
      phases.push(p);
      jalon.phases.push(p);
    }
    return jalon;
  });
  const n = phases.length,
    tours = borne(n / PAR_TOUR, 1.2, 5),
    unites = Math.max(1, n - 1 + ECART * (jalons.length - 1));
  const haut = HAUTEUR_TOUR * tours,
    pas = haut / unites,
    bas = -3.5,
    depasse = 7;
  const angle = (y) => (y / haut) * tours * Math.PI * 2;
  for (const p of phases) {
    p.y = n === 1 ? haut / 2 : (p.i + p.jalon.ji * ECART) * pas;
    p.theta = angle(p.y);
  }
  for (const j of jalons) j.yMil = (j.phases[0].y + j.phases.at(-1).y) / 2;
  const jour = phases.find((p) => p.st === "active") ?? phases.find((p) => p.st === "todo") ?? phases.at(-1);
  return { phases, jalons, jour, haut, bas, depasse, pas, tours, angle, u: (y) => (y - bas) / (haut + depasse - bas) };
}
