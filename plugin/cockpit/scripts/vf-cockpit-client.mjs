// vf-cockpit-client — la page de suivi destinée au client (verbe `client` du lanceur).
// Principe : liste blanche. Aucun texte du lab n'entre dans la page ; elle ne porte que les textes de <lab>/CLIENT.md, écrits pour le client,
// et des états calculés depuis la feuille de route : celui de chaque étape, et l'avancement de ses phases en quarts, sans nom ni numéro.
// Une phase que CLIENT.md ne cite pas n'apparaît que dans le terminal.
// Exports : lireTextes(md) -> { titre, intro, etapes, attendu } · versClient(graphe, textes) -> { page, avis } · modele(graphe) -> texte
//           ecrireClient(lab, sortie, date) -> { fichier, avis } ; toute erreur porte le code 4 (rien n'est écrit) et un message en français.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { buildProjectGraph } from './vf-cockpit-project.mjs';
import { confiner, engineDir, verifierSortie } from './vf-cockpit-paths.mjs';
import { pageClient } from './vf-cockpit-client-page.mjs';

export const FICHIER_TEXTES = 'CLIENT.md';
const A_ECRIRE = 'À ÉCRIRE';
const ATTENDU = /^ce qu['’]on attend de vous$/i;
const refus = (message) => Object.assign(new Error(message), { code: 4 });

export function lireTextes(md) {
  const r = { titre: '', intro: '', etapes: [], attendu: [] };
  let section = null;
  const intro = [];
  for (const brut of String(md).replace(/<!--[\s\S]*?-->/g, '').split(/\r?\n/)) {
    const ligne = brut.trim(), h1 = /^#\s+(.+)$/.exec(ligne), h2 = /^##\s+(.+)$/.exec(ligne);
    if (h1 && !r.titre) { r.titre = h1[1]; continue; }
    if (h2) { section = { titre: h2[1], attendu: ATTENDU.test(h2[1]), phases: [], lignes: [] }; if (!section.attendu) r.etapes.push(section); continue; }
    if (!ligne) continue;
    if (!section) { intro.push(ligne); continue; }
    if (section.attendu) { r.attendu.push(ligne.replace(/^[-*]\s+/, '')); continue; }
    const p = /^phases?\s*:\s*(.+)$/i.exec(ligne);
    if (p) section.phases.push(...p[1].split(',').map((x) => x.trim()).filter(Boolean)); else section.lignes.push(ligne);
  }
  r.intro = intro.join(' ');
  r.etapes = r.etapes.map((s) => ({ titre: s.titre, phases: s.phases, texte: s.lignes.join(' ') }));
  if (!r.titre) throw refus(`${FICHIER_TEXTES} : il manque le titre du projet (« # Titre »).`);
  if (!r.etapes.length) throw refus(`${FICHIER_TEXTES} : aucune étape (« ## Nom de l'étape »).`);
  if ([r.titre, r.intro, ...r.attendu, ...r.etapes.flatMap((e) => [e.titre, e.texte])].some((t) => t.includes(A_ECRIRE))) { // garde:a-ecrire
    throw refus(`${FICHIER_TEXTES} : il reste un texte « ${A_ECRIRE} ». La page part chez un client : complétez-le ou retirez la section.`);
  }
  return r;
}

const phasesDe = (graphe) => (graphe.nodes ?? []).filter((n) => n.kind === 'phase');
const commencee = (n) => (n.st && n.st !== 'todo') || (n.avancement?.plans?.faits ?? 0) > 0;
const QUARTS = 4; // le même nombre que dans assets/client/20-modele.js
function astre(n) { // une phase, vue par le client : un point plus ou moins plein
  if (n.st === 'done') return { st: 'done', faits: QUARTS };
  const { total = 0, faits = 0 } = n.avancement?.plans ?? {};
  return { st: commencee(n) ? 'active' : 'todo', faits: total ? Math.min(QUARTS - 1, Math.round((QUARTS * faits) / total)) : 0 };
}
const numero = (n) => String(n.num ?? '');

function trouver(phases, ref, etape) {
  const exact = phases.filter((n) => n.id === ref), liste = exact.length ? exact : phases.filter((n) => numero(n) === ref);
  if (!liste.length) throw refus(`${FICHIER_TEXTES}, étape « ${etape} » : la phase ${ref} n'existe pas dans la feuille de route.`);
  if (liste.length > 1) {
    throw refus(`${FICHIER_TEXTES}, étape « ${etape} » : la phase ${ref} est ambiguë, citez son identifiant (${liste.map((n) => n.id).join(', ')}).`);
  }
  return liste[0];
}

export function versClient(graphe, textes) {
  const phases = phasesDe(graphe), citees = new Map(), avis = [];
  const etapes = textes.etapes.map((e) => {
    if (!e.phases.length) throw refus(`${FICHIER_TEXTES}, étape « ${e.titre} » : il manque la ligne « Phases : 1, 2 ».`);
    const siennes = e.phases.map((ref) => trouver(phases, ref, e.titre));
    for (const n of siennes) {
      if (citees.has(n.id)) throw refus(`${FICHIER_TEXTES} : la phase ${numero(n) || n.id} est citée deux fois.`);
      citees.set(n.id, e.titre);
      if (n.st === 'blocked') avis.push(`« ${e.titre} » contient une phase bloquée (${numero(n) || n.id}) : le client lira « En cours ».`);
    }
    const etat = siennes.every((n) => n.st === 'done') ? 'fait' : siennes.some(commencee) ? 'cours' : 'venir';
    return { titre: e.titre, texte: e.texte, etat, astres: siennes.map(astre) }; // garde:liste-blanche — aucun texte du lab
  });
  const absentes = phases.filter((n) => !citees.has(n.id)).map((n) => numero(n) || n.id);
  if (absentes.length) avis.push(`phases absentes de la page client : ${absentes.join(', ')}`);
  return { page: { titre: textes.titre, intro: textes.intro, attendu: textes.attendu, etapes }, avis };
}

// Le modèle à compléter : une étape par jalon. Il reste sur le poste ; ses « À ÉCRIRE » empêchent de l'envoyer tel quel.
export function modele(graphe) {
  const phases = phasesDe(graphe), jalons = (graphe.nodes ?? []).filter((n) => n.kind === 'jalon');
  const bloc = (nom, liste) => {
    const rappel = liste.map((n) => `${numero(n) || n.id} : ${n.label}`).join('\n').replaceAll('--', '- -');
    return `## ${A_ECRIRE} : nom simple de l'étape\nPhases : ${liste.map((n) => n.id).join(', ')}\n${A_ECRIRE} : une ou deux phrases sans mot technique.\n`
      + `<!-- Pour mémoire, jamais dans la page. ${String(nom).replaceAll('--', '- -')}\n${rappel}\n-->\n`;
  };
  const blocs = jalons.map((j) => [j.label, phases.filter((n) => n.parent === j.id)]).filter(([, l]) => l.length).map(([nom, l]) => bloc(nom, l));
  const seules = phases.filter((n) => !jalons.some((j) => j.id === n.parent));
  if (seules.length) blocs.push(bloc('Phases sans jalon', seules));
  return `# ${A_ECRIRE} : le nom du projet, vu par le client\n${A_ECRIRE} : une phrase qui dit ce que le projet va changer pour lui.\n\n${blocs.join('\n')}\n`
    + `## Ce qu'on attend de vous\n- ${A_ECRIRE} : une action attendue du client, ou retirez cette section\n`;
}

const nomFichier = (titre) => titre.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase()
  .replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '').slice(0, 60);

export function ecrireClient(lab, sortie, date = new Date()) {
  const dossier = path.join(sortie, 'client'), source = path.join(lab, FICHIER_TEXTES);
  confiner(lab, dossier); // avant toute création : un dossier de sortie remplacé par un lien ne reçoit rien
  const ecrire = (nom, texte) => {
    fs.mkdirSync(dossier, { recursive: true });
    verifierSortie(lab, dossier);
    const f = confiner(lab, path.join(dossier, nom));
    fs.writeFileSync(f, texte);
    return f;
  };
  const graphe = buildProjectGraph(lab);
  if (!phasesDe(graphe).length) throw refus('aucune phase dans la feuille de route : rien à montrer au client.');
  if (!fs.existsSync(source)) {
    const f = ecrire('CLIENT.modele.md', modele(graphe));
    throw refus(`${FICHIER_TEXTES} absent : aucune page écrite.\nModèle à compléter : ${f}\n`
      + `Une fois relu, posez-le à la racine du lab sous le nom ${FICHIER_TEXTES}.`);
  }
  const assets = path.join(engineDir(path.dirname(fileURLToPath(import.meta.url))).chemin ?? '', 'assets');
  const { page, avis } = versClient(graphe, lireTextes(fs.readFileSync(source, 'utf8')));
  return { fichier: ecrire(`suivi-${nomFichier(page.titre) || 'projet'}.html`, pageClient(page, date, assets)), avis };
}
