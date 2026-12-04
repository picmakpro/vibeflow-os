// probe-counters.mjs — six compteurs tirés des événements NDJSON (92-06, P92-D-14), refus du plugin à part (P92-D-19).
import { stepsOf } from './probe-ndjson.mjs';

export const COUNTERS = Object.freeze(['json_invalide', 'args_vides', 'narration_sans_appel', 'reasoning_400', 'appels_repetes', 'reponses_vides']);

// Champs requis par outil ; chaque entrée liste les noms acceptés (alias d'un même champ).
const REQUIRED = {
  read: [['path', 'filePath', 'file_path']],
  write: [['path', 'filePath', 'file_path'], ['content']],
  edit: [['path', 'filePath', 'file_path'], ['oldString', 'old_string'], ['newString', 'new_string']],
  shell: [['command', 'cmd']],
  subagent: [['agent', 'subagent_type']],
};
const JSON_RE = /json|parse|unexpected token|invalid (input|arguments)/i;

const stateOf = (u) => u?.part?.state ?? {};
const toolOf = (u) => String(u?.part?.tool ?? '');
const flat = (v) => (typeof v === 'string' ? v : JSON.stringify(v ?? ''));
const errorText = (u) => `${flat(stateOf(u).error)} ${flat(stateOf(u).output)}`;
const isError = (u) => stateOf(u).status === 'error';

// Refus du plugin VibeFlow chargé dans l'environnement de la sonde : jamais un défaut du modèle (P92-D-19).
export const isPluginRefusal = (u) => u?.type === 'tool_use' && isError(u) && errorText(u).includes('VF-GARDE');
export const pluginRefusalsOf = (events) => events.filter(isPluginRefusal).map(toolOf);

function emptyArgs(u) {
  const input = stateOf(u).input;
  if (input === null || typeof input !== 'object' || Object.keys(input).length === 0) return true;
  const req = REQUIRED[toolOf(u)];
  if (!req) return false;
  return req.some((names) => !names.some((n) => input[n] !== undefined && input[n] !== null && input[n] !== ''));
}

// Séries de ≥ 3 appels consécutifs identiques (même outil, même input sérialisé) : une série compte 1.
function repeatedSeries(tools) {
  let n = 0;
  let run = 0;
  let prev = null;
  for (const u of tools) {
    const key = `${toolOf(u)}\u0000${JSON.stringify(stateOf(u).input ?? null)}`;
    run = key === prev ? run + 1 : 1;
    prev = key;
    if (run === 3) n++;
  }
  return n;
}

export function countAll(events, { sentinel = null, opsRemaining = 1 } = {}) {
  const c = Object.fromEntries(COUNTERS.map((k) => [k, 0]));
  const kept = events.filter((e) => !isPluginRefusal(e));
  const tools = kept.filter((e) => e.type === 'tool_use');
  for (const u of tools) {
    if (isError(u) && JSON_RE.test(errorText(u))) c.json_invalide++;
    if (emptyArgs(u)) c.args_vides++;
  }
  for (const e of kept) {
    const blob = e.type === 'error' || (e.type === 'tool_use' && isError(e)) ? flat(e) : '';
    if (/\b400\b/.test(blob) && blob.includes('reasoning_content')) c.reasoning_400++;
  }
  c.appels_repetes = repeatedSeries(tools);
  // Pas non filtrés : un pas qui n'a que des appels refusés par le plugin n'est pas une réponse vide.
  for (const s of stepsOf(events)) {
    if (!s.finish) continue;
    const hasText = s.text.trim().length > 0;
    if (!hasText && s.tools.length === 0) c.reponses_vides++;
    const stop = s.finish.part?.reason === 'stop';
    const sentinelSeen = sentinel !== null && s.text.includes(sentinel);
    if (stop && hasText && s.tools.length === 0 && !sentinelSeen && opsRemaining > 0) c.narration_sans_appel++;
  }
  return c;
}
