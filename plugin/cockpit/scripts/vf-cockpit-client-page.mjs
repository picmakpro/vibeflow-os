// vf-cockpit-client-page — la page de suivi du client : un seul fichier HTML, sans aucun appel réseau (politique de contenu fermée).
// Elle assemble des fichiers du module : vendor/three (moteur 3D), client/*.js (la scène, dans l'ordre des noms), client/client.css, Inter.
// La liste des étapes est aussi écrite dans le HTML : elle s'affiche sans JavaScript ou sans WebGL, s'imprime, et se lit au lecteur d'écran.
// Export : pageClient({ titre, intro, attendu, etapes: [{ titre, texte, etat, astres }] }, date, assets) -> HTML.
import fs from 'node:fs';
import path from 'node:path';

const ECHAP = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' };
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ECHAP[c]); // garde:echappement
const ETATS = { fait: 'Terminé', cours: 'En cours', venir: 'À venir' };
const POLITIQUE = "default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; font-src data:; img-src data: blob:; "
  + "base-uri 'none'; form-action 'none'";
const POLICE = 'inter-latin-wght-normal.woff2';

function bilan(etapes) {
  const n = etapes.length, faites = etapes.filter((e) => e.etat === 'fait').length, s = faites > 1 ? 's' : '';
  return faites === n ? 'Toutes les étapes sont terminées' : `${faites} étape${s} sur ${n} terminée${s}`;
}

function script(assets) {
  const lire = (...f) => fs.readFileSync(path.join(assets, ...f), 'utf8'), dossier = path.join(assets, 'client');
  const scene = fs.readdirSync(dossier).filter((f) => /^\d\d-.*\.js$/.test(f)).sort().map((f) => lire('client', f)).join('\n');
  const texte = `(() => {\n'use strict';\n${lire('vendor', 'three', 'three-client.js')}\n${scene}\n})();`;
  if (/<\/script/i.test(texte)) throw Object.assign(new Error('page client : un script du module contient une fermeture de balise.'), { code: 3 });
  return texte;
}

export function pageClient({ titre, intro, attendu = [], etapes }, date, assets) {
  const jour = date.toLocaleDateString('fr-FR', { day: 'numeric', month: 'long', year: 'numeric' });
  const liste = etapes.map((e) => `<li class="etape ${e.etat}"><b>${esc(e.titre)}</b> <i>${ETATS[e.etat]}</i><br>${esc(e.texte)}</li>`).join('\n');
  const demandes = attendu.map((a) => `<li>${esc(a)}</li>`).join('');
  const donnees = JSON.stringify({ titre, jour, attendu, etapes }).replace(/</g, '\\u003c');
  const police = fs.readFileSync(path.join(assets, 'vendor', 'fonts', POLICE)).toString('base64');
  return `<!DOCTYPE html>
<html lang="fr">
<head>
<meta charset="utf-8">
<meta http-equiv="Content-Security-Policy" content="${POLITIQUE}">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${esc(titre)}</title>
<style>
@font-face { font-family: "Inter Variable"; font-weight: 100 900; src: url(data:font/woff2;base64,${police}) format("woff2"); }
${fs.readFileSync(path.join(assets, 'client', 'client.css'), 'utf8')}</style>
</head>
<body>
<div id="colonne" class="couche">
<h1>${esc(titre)}</h1>
<p id="intro">${esc(intro)}</p>
<div id="total">${bilan(etapes)}</div>
<div id="sous-total">Mis à jour le ${jour}</div>
<div id="rail"></div>
${demandes ? `<div id="attente"><h2>Ce qu'on attend de vous</h2><ul>${demandes}</ul></div>` : ''}
</div>
<div id="fiche" class="couche" aria-live="polite"></div>
<div id="commandes" class="couche">
<button id="v-helice" aria-pressed="true">Hélice</button><button id="v-plat" aria-pressed="false">À plat</button><span class="sep"></span>
<button id="b-presenter">Présenter</button><button id="b-rejouer">Revoir</button>
</div>
<div id="visite" class="couche" hidden>
<div class="dit" aria-live="polite"></div>
<div class="suite"><button id="n-avant">Précédent</button><span></span><button id="n-apres">Suivant</button><button id="n-fin">Quitter</button></div>
</div>
<div id="etiquettes"></div>
<ol id="liste">
${liste}
</ol>
<script type="application/json" id="donnees">${donnees}</script>
<script>${script(assets)}</script>
</body>
</html>
`;
}
