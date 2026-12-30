// vf-cockpit-client-page — la page de suivi du client : un seul fichier HTML, sans aucun appel réseau (politique de contenu fermée).
// La liste des étapes est écrite dans le HTML : elle se lit sans JavaScript (aperçu d'un courriel, impression). L'hélice s'ajoute par-dessus.
// Export : pageClient({ titre, intro, attendu, etapes: [{ titre, texte, etat }] }, date) -> HTML. Couleurs : jetons de DESIGN.md.
import { scene } from './vf-cockpit-client-scene.mjs';

const ECHAP = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' };
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ECHAP[c]); // garde:echappement
const ETATS = { fait: 'Terminé', cours: 'En cours', venir: 'À venir' };
const POLITIQUE = "default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; base-uri 'none'; form-action 'none'";

const STYLE = `
:root { color-scheme: dark; --bg: #0f0f0f; --surface: #191919; --text: #ececec; --text-2: #c6c6c6; --hair: rgba(255,255,255,.1);
  --fait: #9ece6a; --cours: #ffe08a; --venir: #a8a8a8; }
* { box-sizing: border-box; }
body { margin: 0; background: var(--bg); color: var(--text); font: 18px/1.55 system-ui, -apple-system, "Segoe UI", Roboto, sans-serif; }
#contenu { max-width: 760px; margin: 0 auto; padding: 44px 24px 64px; }
header { position: relative; z-index: 2; }
h1 { margin: 0; padding-right: 170px; font-size: clamp(27px, 4.6vw, 38px); font-weight: 600; line-height: 1.2; text-wrap: balance; }
.intro { margin: 10px 0 0; color: var(--text-2); }
.bilan { margin: 20px 0 0; font-size: 21px; font-weight: 600; }
#attendu { margin: 30px 0 0; padding: 18px 22px; border-radius: 16px; background: var(--surface); }
#attendu h2 { margin: 0; font-size: 20px; color: var(--cours); } #attendu ul { margin: 8px 0 0; padding-left: 22px; }
ol { list-style: none; margin: 34px 0 0; padding: 0; }
.etape { position: relative; padding: 0 0 32px 46px; }
.etape::before { content: ""; position: absolute; left: 11px; top: 14px; bottom: -14px; width: 2px; background: var(--hair); }
.etape:last-child::before { display: none; } .etape.fait::before { background: var(--fait); opacity: .55; }
.pt { position: absolute; left: 2px; top: 4px; width: 20px; height: 20px; border-radius: 50%; border: 2px solid var(--c); background: var(--bg); }
.fait { --c: var(--fait); } .cours { --c: var(--cours); } .venir { --c: var(--venir); }
.fait .pt { background: var(--c); } .cours .pt { background: radial-gradient(circle, var(--c) 45%, var(--bg) 50%); }
.etat { margin: 0; font-size: 16px; font-weight: 600; color: var(--c); }
.etape h2 { margin: 1px 0 0; font-size: 22px; font-weight: 600; line-height: 1.3; } .etape h2 + p { margin: 5px 0 0; color: var(--text-2); }
footer { color: var(--venir); font-size: 16px; }
#toile { position: fixed; inset: 0; width: 100%; height: 100%; z-index: 1; display: none; touch-action: none; }
#vue { position: fixed; z-index: 3; top: 24px; right: 24px; padding: 11px 20px; border: 0; border-radius: 999px; cursor: pointer;
  font: inherit; font-size: 17px; font-weight: 600; background: var(--text); color: var(--bg); }
#vue:focus-visible { outline: 3px solid var(--cours); outline-offset: 3px; } #vue[hidden] { display: none; }
main, footer { transition: opacity .45s; }
.anime #toile { display: block; } .helice main, .helice footer { opacity: 0; pointer-events: none; } .helice { overflow: hidden; }
.anime .pt { visibility: hidden; }
@media (max-width: 700px) { #contenu { padding: 26px 20px 96px; } h1 { padding-right: 0; } .helice .intro { display: none; }
  #vue { top: auto; bottom: 20px; right: 50%; transform: translateX(50%); white-space: nowrap;
    box-shadow: 0 0 26px 22px var(--bg); } }
@media print { :root { color-scheme: light; --bg: #fff; --surface: #f3f3f1; --text: #161616; --text-2: #3f3f3f; --hair: #bbb; --fait: #007f3d;
  --cours: #986300; --venir: #595959; } #toile, #vue { display: none !important; } main, footer { opacity: 1 !important; }
  .pt { visibility: visible !important; } .etape { break-inside: avoid; } }
`;

function bilan(etapes) {
  const n = etapes.length, faites = etapes.filter((e) => e.etat === 'fait').length;
  if (faites === n) return 'Toutes les étapes sont terminées.';
  return `${faites} étape${faites > 1 ? 's' : ''} sur ${n} terminée${faites > 1 ? 's' : ''}`;
}

export function pageClient({ titre, intro, attendu = [], etapes }, date) {
  const jour = date.toLocaleDateString('fr-FR', { day: 'numeric', month: 'long', year: 'numeric' });
  const liste = etapes.map((e) => `<li class="etape ${e.etat}"><i class="pt"></i><p class="etat">${ETATS[e.etat]}</p><h2>${esc(e.titre)}</h2>`
    + `${e.texte ? `<p>${esc(e.texte)}</p>` : ''}</li>`).join('\n');
  const demandes = attendu.map((a) => `<li>${esc(a)}</li>`).join('');
  const demande = demandes ? `<section id="attendu"><h2>Ce qu'on attend de vous</h2><ul>${demandes}</ul></section>` : '';
  return `<!DOCTYPE html>
<html lang="fr">
<head>
<meta charset="utf-8">
<meta http-equiv="Content-Security-Policy" content="${POLITIQUE}">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${esc(titre)}</title>
<style>${STYLE}</style>
</head>
<body>
<canvas id="toile" aria-hidden="true"></canvas>
<button id="vue" type="button" hidden></button>
<div id="contenu">
<header><h1>${esc(titre)}</h1>${intro ? `<p class="intro">${esc(intro)}</p>` : ''}<p class="bilan">${bilan(etapes)}</p></header>
<main>${demande}
<ol>
${liste}
</ol></main>
<footer>Mis à jour le ${jour}</footer>
</div>
<script>(${scene.toString()})();</script>
</body>
</html>
`;
}
