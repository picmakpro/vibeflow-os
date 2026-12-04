// probe-verdict.mjs — règles garder / basculer / instable et code de sortie (92-06, P92-D-14, P92-D-19).
import { COUNTERS } from './probe-counters.mjs';
import { providerErrorLabel } from './probe-ndjson.mjs';

const count = (v) => (Array.isArray(v) ? v.length : Number(v) || 0);

// Une passe est propre si les six compteurs valent 0, si toute opération est vérifiée sur disque
// (choix (a) du plan) et si le plugin n'a rien refusé.
export function isCleanPass({ counters = {}, unverifiedOps = [], pluginRefusals = [] } = {}) {
  return COUNTERS.every((k) => !counters[k]) && count(unverifiedOps) === 0 && count(pluginRefusals) === 0;
}

const switchHint = (profile, role, fallback) => (profile
  ? `basculer sur le repli ${fallback} : node "$VF_OPENCODE_ROOT/tools/vf-config.mjs" models ${profile} --fallback ${role}`
  : 'basculer : aucun repli connu hors profil');

// passes : 1 ou 2 passes { counters, unverifiedOps, pluginRefusals }. Rend { status, text }.
// status : garder | a_rejouer | basculer | instable | non_concluant (jamais attribué au modèle).
export function verdictOf(passes, { profile = null, role = null, fallback = null, witness = false } = {}) {
  // F2 : une erreur de fournisseur (429, quota) rend la mesure impossible : ni harnais sale, ni défaut du modèle.
  const down = [...new Map(passes.flatMap((p) => p.providerErrors ?? []).map((x) => [`${x.code}|${x.status}`, x])).values()];
  if (down.length > 0) {
    return { status: 'non_concluant', text: `NON CONCLUANT : ${witness ? 'témoin' : 'modèle'} indisponible (${providerErrorLabel(down)})` };
  }
  const refused = passes.find((p) => count(p.pluginRefusals) > 0);
  if (refused) {
    const tool = [...new Set(refused.pluginRefusals)].join(', ') || 'inconnu';
    return { status: 'non_concluant', text: `NON CONCLUANT (refus du plugin : ${tool})` };
  }
  const [first, second] = passes;
  if (!first) return { status: 'non_concluant', text: 'NON CONCLUANT (aucune passe)' };
  if (isCleanPass(first)) return { status: 'garder', text: 'garder (n = 1)' };
  if (!second) return { status: 'a_rejouer', text: 'passe sale : seconde passe requise' };
  if (isCleanPass(second)) return { status: 'instable', text: 'instable (non reproductible)' };
  return { status: 'basculer', text: switchHint(profile, role, fallback) };
}

// Précédence 1 > 3 > 0. Un résultat non mesuré ou non concluant ne vaut jamais 0 ; une liste vide non plus.
export function exitCodeOf(results) {
  if (!results.length) return 3;
  if (results.some((r) => r.status === 'basculer' || r.status === 'instable' || r.status === 'a_rejouer')) return 1;
  if (results.some((r) => r.status === 'non_mesure' || r.status === 'non_concluant')) return 3;
  return 0;
}
