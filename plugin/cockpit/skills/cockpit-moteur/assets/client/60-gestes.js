// 60-gestes.js — souris, doigts et clavier.
// ---------------------------------------------------------------- Gestes
const pointeurs = new Map();
let parcouru = 0,
  ecartDoigts = 0;
function monter(dy) {
  // on grimpe en suivant la spirale : la caméra tourne avec les brins
  if (etat.mode) finirMode();
  if (etat.choix) {
    etat.choix = null;
    panneaux();
  }
  if (but.d > 40) {
    but.d = 36;
    but.y = borne(cam.y, 0, M.haut);
  }
  const y = borne(but.y + dy, 0, M.haut);
  but.az += M.angle(y - but.y);
  but.y = y;
}
const zoomer = (f) => {
  if (!etat.plat) but.d = borne(but.d * f, 16, distVue() * 1.3);
};
toile.addEventListener(
  "wheel",
  (ev) => {
    ev.preventDefault();
    if (etat.plat) return;
    if (ev.ctrlKey) zoomer(Math.exp(ev.deltaY * 0.01));
    else monter(-ev.deltaY * (ev.deltaMode ? 20 : 1) * 0.022);
  },
  { passive: false },
);
function sous(x, y) {
  let mieux = null,
    dm = 1e9;
  for (const p of M.phases) {
    if (!p.ecran) continue;
    const d = Math.hypot(p.ecran.x - x, p.ecran.y - y),
      r = Math.max(14, p.ecran.r + 5);
    if (d < r && p.ecran.z + d * 0.02 < dm) {
      dm = p.ecran.z + d * 0.02;
      mieux = p;
    }
  }
  return mieux;
}
toile.addEventListener("pointerdown", (ev) => {
  document.activeElement?.blur?.();
  toile.setPointerCapture(ev.pointerId);
  pointeurs.set(ev.pointerId, [ev.clientX, ev.clientY]);
  parcouru = 0;
  ecartDoigts = 0;
});
toile.addEventListener("pointermove", (ev) => {
  const a = pointeurs.get(ev.pointerId);
  if (!a) {
    etat.survol = etat.plat ? null : (sous(ev.clientX, ev.clientY)?.jalon ?? null);
    toile.style.cursor = etat.survol ? "pointer" : etat.plat ? "default" : "grab";
    return;
  }
  const dx = ev.clientX - a[0],
    dy = ev.clientY - a[1];
  pointeurs.set(ev.pointerId, [ev.clientX, ev.clientY]);
  parcouru += Math.abs(dx) + Math.abs(dy);
  if (etat.plat) return;
  if (pointeurs.size === 2) {
    const [p, q] = [...pointeurs.values()],
      e = Math.hypot(p[0] - q[0], p[1] - q[1]);
    if (ecartDoigts) zoomer(ecartDoigts / e);
    ecartDoigts = e;
    return;
  }
  but.az += dx * 0.006;
  if (ev.pointerType === "touch") {
    if (parcouru > 12) monter(dy * 0.05);
  } else but.el = borne(but.el + dy * 0.004, -0.5, 1.2);
});
const lacher = (ev) => {
  if (pointeurs.delete(ev.pointerId) && ev.type === "pointerup" && parcouru < 6 && !etat.plat) {
    const p = sous(ev.clientX, ev.clientY);
    if (p) aller(p.jalon);
  }
};
toile.addEventListener("pointerup", lacher);
toile.addEventListener("pointercancel", lacher);
toile.addEventListener("pointerleave", () => {
  etat.survol = null;
});
addEventListener("keydown", (ev) => {
  if (ev.metaKey || ev.ctrlKey || ev.altKey) return;
  const dans = ev.target.closest?.("button");
  if (etat.visite >= 0) {
    // en présentation, une télécommande suffit
    if (["ArrowRight", "ArrowDown", "PageDown"].includes(ev.key) || ([" ", "Enter"].includes(ev.key) && !dans)) {
      ev.preventDefault();
      visiter(etat.visite + 1);
    } else if (["ArrowLeft", "ArrowUp", "PageUp"].includes(ev.key)) {
      ev.preventDefault();
      visiter(etat.visite - 1);
    } else if (ev.key === "Escape") quitter();
    return;
  }
  const k = ev.key,
    sens = ["ArrowUp", "ArrowRight"].includes(k) ? 1 : ["ArrowDown", "ArrowLeft"].includes(k) ? -1 : 0;
  if (k === "Escape") {
    if (etat.mode) finirMode();
    else aller(null);
  } else if (k === " " && !dans) {
    ev.preventDefault();
    plier(!etat.plat);
  } else if (k === "p" || k === "P") presenter();
  else if (sens && !etat.plat) {
    ev.preventDefault();
    aller(M.jalons[etat.choix ? borne(etat.choix.ji + sens, 0, M.jalons.length - 1) : M.jour.jalon.ji]);
  }
});
