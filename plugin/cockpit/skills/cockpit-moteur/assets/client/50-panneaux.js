// 50-panneaux.js — étiquettes, fiche d'une étape, commandes et présentation guidée.
// ---------------------------------------------------------------- Étiquettes
let etiqJour;
function etiquette(classe, couleur, html, clic) {
  const el = document.createElement("button");
  el.className = `etiq ${classe}`;
  el.innerHTML = html;
  el.onclick = clic;
  el.tabIndex = -1;
  if (couleur) el.style.setProperty("--c", couleur);
  $("etiquettes").append(el);
  return { el, a: 0, vu: -1, w: 0, h: 0 };
}
function mesurer() {
  for (const e of [...M.jalons.map((j) => j.etiq), etiqJour]) {
    e.w = e.el.offsetWidth;
    e.h = e.el.offsetHeight;
  }
}
function poser(e, x, y, visible, dt) {
  e.a += ((visible ? 1 : 0) - e.a) * (reduit ? 1 : 1 - Math.exp(-dt * 9));
  if (e.a < 0.01 && !visible) {
    if (e.vu !== 0) {
      e.el.style.visibility = "hidden";
      e.vu = 0;
    }
    return;
  }
  e.el.style.visibility = "visible";
  e.vu = 1;
  e.el.style.opacity = e.a.toFixed(3);
  e.el.style.pointerEvents = visible ? "" : "none";
  e.el.style.transform = `translate(${x.toFixed(1)}px, ${y.toFixed(1)}px)`;
}

// ---------------------------------------------------------------- Panneaux
function compteur(n) {
  $("total").textContent =
    n === M.jalons.length ? "Toutes les étapes sont terminées" : `${n} étape${n > 1 ? "s" : ""} sur ${M.jalons.length} terminée${n > 1 ? "s" : ""}`;
}
addEventListener("beforeprint", () => compteur(M.finies)); // imprimée pendant l'animation, la feuille porte le vrai compte
function panneaux() {
  const j = etat.choix,
    f = $("fiche");
  document.body.classList.toggle("dedans", !!j);
  $("rail").classList.toggle("choix", !!j);
  for (const el of $("rail").children) el.classList.toggle("ici", !!j && Number(el.dataset.j) === j.ji);
  f.classList.toggle("visible", !!j);
  if (!j) return;
  f.style.setProperty("--c", j.couleur);
  f.scrollTop = 0;
  const bouton = (i, mot) => `<button data-j="${i}" ${i < -1 || i >= M.jalons.length ? "disabled" : ""}>${mot}</button>`;
  const pas = bouton(j.ji ? j.ji - 1 : -2, "Précédente") + bouton(-1, "Tout voir") + bouton(j.ji + 1, "Suivante");
  f.innerHTML = `<div class="tete">Étape ${j.ji + 1} sur ${M.jalons.length}</div><div class="grand">${esc(j.titre)}</div>
    <div class="role">${MOTS[j.etat]}</div><p>${esc(j.texte)}</p><div class="pas">${pas}</div>`;
}
function aller(j) {
  if (etat.mode) finirMode();
  if (etat.plat && j) return;
  etat.choix = j ?? null;
  viser();
  panneaux();
}
document.addEventListener("click", (ev) => {
  const b = ev.target.closest("[data-j]");
  if (b) aller(M.jalons[Number(b.dataset.j)]);
});

const presser = (id, v) => $(id).setAttribute("aria-pressed", String(v));
function plier(v) {
  aller(null);
  etat.plat = v;
  presser("v-helice", !v);
  presser("v-plat", v);
  document.body.classList.toggle("plat", v);
  disposer();
  mesurer();
}
function rejouer() {
  // l'hélice se replie d'abord vers son pied, puis repousse : jamais de coupure
  const c = etat.croit;
  if (etat.plat) plier(false);
  aller(null);
  etat.croit = reduit ? 0 : c;
  etat.mode = "repli";
  $("b-rejouer").textContent = "Passer";
}
function finirMode() {
  etat.mode = null;
  if (reduit) etat.croit = 1.05;
  $("b-rejouer").textContent = "Revoir";
  compteur(M.finies);
  viser();
}
$("v-helice").onclick = () => plier(false);
$("v-plat").onclick = () => plier(true);
$("b-rejouer").onclick = () => (etat.mode ? finirMode() : rejouer());

// ---------------------------------------------------------------- Présenter : un parcours écrit à partir du projet lui-même
let parcours = [];
function ecrireParcours() {
  const js = M.jalons,
    premiere = js[0],
    encours = js.filter((j) => j.etat === "cours"),
    livrees = js.filter((j) => j.etat === "fait" && j !== premiere);
  const suite = js.find((j) => j.etat === "venir"),
    voir = (titre, j) => [`${titre} : ${j.titre}`, esc(j.texte), () => aller(j)];
  return [
    ["Votre projet, depuis le premier jour", "Il naît en bas et monte avec le temps. Chaque partie terminée s'allume.", () => rejouer()],
    voir("Le point de départ", premiere),
    ...livrees.map((j) => voir("Déjà en place", j)),
    ...encours.filter((j) => j !== premiere).map((j) => voir("En ce moment", j)),
    suite && suite !== premiere && voir("La suite", suite),
    depart.attendu.length && ["Ce qu'on attend de vous", `<ul>${depart.attendu.map((a) => `<li>${esc(a)}</li>`).join("")}</ul>`, () => aller(null)],
    [
      "Tout votre projet, à plat",
      "Les mêmes étapes, dépliées, dans l'ordre.",
      () => {
        aller(null);
        plier(true);
      },
    ],
    [depart.titre, "Et on revient à la vue d'ensemble.", () => aller(null)],
  ].filter(Boolean);
}
function visiter(i) {
  if (i < 0) return;
  if (i >= parcours.length) {
    quitter();
    return;
  }
  etat.visite = i;
  if (etat.plat) plier(false);
  const [t, x, faire] = parcours[i];
  $("visite").querySelector(".dit").innerHTML = `<b>${esc(t)}</b><div>${x}</div>`;
  $("visite").querySelector(".suite span").textContent = `${i + 1} sur ${parcours.length}`;
  $("n-avant").disabled = i === 0;
  $("n-apres").textContent = i === parcours.length - 1 ? "Terminer" : "Suivant";
  faire();
}
function presenter() {
  parcours = ecrireParcours();
  document.body.classList.add("visite");
  $("visite").hidden = false;
  visiter(0);
}
function quitter() {
  etat.visite = -1;
  document.body.classList.remove("visite");
  $("visite").hidden = true;
  if (etat.plat) plier(false);
  aller(null);
}
$("b-presenter").onclick = presenter;
$("n-avant").onclick = () => visiter(etat.visite - 1);
$("n-apres").onclick = () => visiter(etat.visite + 1);
$("n-fin").onclick = quitter;
