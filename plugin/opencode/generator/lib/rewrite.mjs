// rewrite.mjs — réécrivain ordonné R1-R14 (P90-D-06), notices, comptage résiduel et contrôle des
// exceptions (OCED-05). Pure : aucune lecture disque, zéro dépendance.
//
// Algorithme : un seul balayage de gauche à droite par ligne. À chaque position, la PREMIÈRE règle de
// la liste qui correspond gagne ; sa sortie est émise et le balayage reprend après la correspondance
// (aucune ré-application sur le texte produit). Réalisation : une RegExp globale combinée, chaque
// règle enveloppée dans un groupe capturant ; le moteur rend la correspondance la plus à gauche et,
// à égalité de position, la première alternative — donc la première règle. Les références arrière
// sont refusées à loadRules (la numérotation des groupes est décalée dans l'alternance).

export const NOTICE_OPEN = '<!-- vf-opencode-notice -->';
export const NOTICE_CLOSE = '<!-- /vf-opencode-notice -->';
export const ENGINE_OPEN = '<!-- vf-opencode-engine-notice -->';
export const ENGINE_CLOSE = '<!-- /vf-opencode-engine-notice -->';

function cmp(a, b) {
  return a < b ? -1 : a > b ? 1 : 0;
}

const BACKREF_RE = /(?:^|[^\\])(?:\\\\)*\\[1-9]/;

// Données du lab (OC-D-21) : un `.claude/` suivi d'un de ces motifs (sources de RegExp, ancrées au début du reste du
// chemin) est une donnée lue par les scripts copiés, pas un résidu. Défaut historique : la mémoire d'agent.
export const DEFAULT_LAB_DATA = Object.freeze(['agent-memory/']);

// Une famille de donnée du lab est BORNÉE (OC-D-22 a) : suivie de `/`, de la fin de la ligne ou d'un caractère qui n'appartient
// pas à un nom (`.claude/memory-old`, `.claude/memoryX`, `.claude/memory.bak` ne sont PAS la famille `memory`). Exceptions :
// une famille qui se termine par `/` (déjà bornée) et la dernière, qui consomme elle-même le caractère suivant.
const NAME_BOUND = '(?![A-Za-z0-9_-]|\\.[A-Za-z0-9_-])';
export function familyRegExp(p, bounded = true) {
  const open = !bounded || p.endsWith('/') || p.startsWith('(?:$');
  return new RegExp(open ? `^(?:${p})` : `^(?:${p})${NAME_BOUND}`);
}

// Vrai si le reste d'un chemin (après `.claude/`) commence par une famille déclarée MAIS sans la borne : le chemin ressemble à
// une donnée du lab sans en être une (`.claude/memory-old`).
export function isUnboundedFamily(rest, labData) {
  const loose = labData.some((p) => familyRegExp(p, false).test(rest));
  return loose && !labData.some((p) => familyRegExp(p).test(rest));
}

// Vrai si la ligne cite au moins un `.claude/<chemin>` de ce type.
export function lineHasUnboundedFamily(line, labData) {
  let from = 0;
  for (;;) {
    const idx = line.indexOf('.claude/', from);
    if (idx === -1) return false;
    if (isUnboundedFamily(line.slice(idx + 8), labData)) return true;
    from = idx + 8;
  }
}

// Valide le schéma (objet ou chaîne JSON) et rend { rules, noticeTriggers, residualTokens, labData }.
export function loadRules(json) {
  const data = typeof json === 'string' ? JSON.parse(json) : json;
  if (!data || !Array.isArray(data.rules)) throw new Error('rewrite: rules.json sans tableau "rules"');
  const ids = new Set();
  const rules = data.rules.map((r) => {
    const id = r && typeof r.id === 'string' ? r.id : '?';
    const bad = (why) => new Error(`rewrite: règle ${id} invalide : ${why}`);
    if (!r || typeof r.id !== 'string' || r.id === '') throw bad('id manquant');
    if (ids.has(r.id)) throw bad('id en double');
    ids.add(r.id);
    if (typeof r.pattern !== 'string' || r.pattern === '') throw bad('pattern manquant');
    if (typeof r.replace !== 'string') throw bad('replace doit être une chaîne');
    if (BACKREF_RE.test(r.pattern)) throw bad('référence arrière interdite');
    let re;
    try {
      re = new RegExp(r.pattern);
    } catch (e) {
      throw bad(`pattern non compilable (${e.message})`);
    }
    if (re.test('')) throw bad('pattern qui accepte la chaîne vide');
    return { id: r.id, pattern: r.pattern, replace: r.replace, doc: typeof r.doc === 'string' ? r.doc : '' };
  });
  const strs = (k) => {
    const v = data[k];
    if (v === undefined) return [];
    if (!Array.isArray(v) || v.some((x) => typeof x !== 'string' || x === '')) {
      throw new Error(`rewrite: "${k}" doit être un tableau de chaînes non vides`);
    }
    return v.slice();
  };
  const labData = data.labData === undefined ? DEFAULT_LAB_DATA.slice() : strs('labData');
  for (const p of labData) {
    try {
      familyRegExp(p);
    } catch (e) {
      throw new Error(`rewrite: labData "${p}" non compilable (${e.message})`);
    }
  }
  return { rules, noticeTriggers: strs('noticeTriggers'), residualTokens: strs('residualTokens'), labData };
}

// Compile les règles (rapport de loadRules ou tableau de règles) en { rewriteLine(line) }.
export function compileRewriter(rulesOrLoaded) {
  const rules = Array.isArray(rulesOrLoaded) ? rulesOrLoaded : rulesOrLoaded.rules;
  const starts = [];
  let n = 1;
  for (const r of rules) {
    starts.push(n);
    const inner = new RegExp(`${r.pattern}|`).exec('').length - 1;
    n += 1 + inner;
  }
  const combined = new RegExp(rules.map((r) => `(${r.pattern})`).join('|'), 'g');
  const expand = (m, i) => {
    const rule = rules[i];
    const base = starts[i];
    return rule.replace.replace(/\$([1-9])/g, (_, k) => {
      const v = m[base + Number(k)];
      return v === undefined ? '' : v;
    });
  };
  function rewriteLine(line) {
    combined.lastIndex = 0;
    let out = '';
    let pos = 0;
    for (;;) {
      const m = combined.exec(line);
      if (m === null) break;
      let i = 0;
      while (m[starts[i]] === undefined) i += 1;
      const rep = expand(m, i);
      if (rep.includes('\n')) throw new Error(`rewrite: la règle ${rules[i].id} produit un saut de ligne`);
      out += line.slice(pos, m.index) + rep;
      pos = m.index + m[0].length;
    }
    return pos === 0 && out === '' ? line : out + line.slice(pos);
  }
  return { rewriteLine };
}

// Réécrit ligne par ligne (indices base 0 du texte reçu) ; les lignes protégées restent telles
// quelles ; le nombre de lignes ne change jamais.
export function rewriteText(text, rewriter, protectedLines = new Set()) {
  const lines = text.split('\n');
  const out = new Array(lines.length);
  for (let i = 0; i < lines.length; i += 1) {
    out[i] = protectedLines.has(i) ? lines[i] : rewriter.rewriteLine(lines[i]);
  }
  if (out.length !== lines.length) throw new Error('rewrite: le nombre de lignes a changé');
  return out.join('\n');
}

// Vrai si un déclencheur (recherche littérale) figure dans le texte source.
export function needsNotice(text, triggers) {
  for (const t of triggers) {
    if (text.includes(t)) return true;
  }
  return false;
}

// Frontmatter (ou rien) + blocs (chacun suivi d'une ligne vide) + corps ; LF ; un seul \n final.
export function assembleDocument({ frontmatter, blocks, body }) {
  let out = '';
  if (frontmatter) out += frontmatter.endsWith('\n') ? frontmatter : `${frontmatter}\n`;
  for (const b of blocks || []) out += `${b.replace(/\n+$/, '')}\n\n`;
  out += body || '';
  out = out.replace(/\r\n/g, '\n').replace(/\n+$/, '');
  return `${out}\n`;
}

// Lignes (base 1) qui appartiennent à un bloc de notice (marqueurs compris).
function noticeLineSet(lines) {
  const skip = new Set();
  let inside = null;
  for (let i = 0; i < lines.length; i += 1) {
    const l = lines[i].trim();
    if (inside === null) {
      if (l === NOTICE_OPEN) inside = NOTICE_CLOSE;
      else if (l === ENGINE_OPEN) inside = ENGINE_CLOSE;
      else continue;
      skip.add(i);
    } else {
      skip.add(i);
      if (l === inside) inside = null;
    }
  }
  return skip;
}

// Résidus : [{ line (base 1), tokens (triés) }]. `.claude/` suivi d'une donnée du lab (labData) n'en est pas un ;
// les blocs de notice (par construction déclarés) sont exclus.
export function findResiduals(text, tokens, labData = DEFAULT_LAB_DATA) {
  const lines = text.split('\n');
  const skip = noticeLineSet(lines);
  const data = labData.map((p) => familyRegExp(p));
  const out = [];
  for (let i = 0; i < lines.length; i += 1) {
    if (skip.has(i)) continue;
    const line = lines[i];
    const hit = [];
    for (const t of tokens) {
      if (t === '.claude/') {
        let from = 0;
        let found = false;
        for (;;) {
          const idx = line.indexOf('.claude/', from);
          if (idx === -1) break;
          const rest = line.slice(idx + 8);
          if (!data.some((re) => re.test(rest))) {
            found = true;
            break;
          }
          from = idx + 8;
        }
        if (found) hit.push(t);
      } else if (line.includes(t)) {
        hit.push(t);
      }
    }
    if (hit.length > 0) out.push({ line: i + 1, tokens: hit.sort(cmp) });
  }
  return out;
}

// Valide { exceptions: [{ path, line, tokens, motif }] } et rend la liste.
export function validateExceptions(json) {
  const data = typeof json === 'string' ? JSON.parse(json) : json;
  if (!data || !Array.isArray(data.exceptions)) throw new Error('exceptions: tableau "exceptions" manquant');
  const seen = new Set();
  data.exceptions.forEach((e, k) => {
    const where = `exceptions[${k}]`;
    if (!e || typeof e !== 'object') throw new Error(`exceptions: ${where} n'est pas un objet`);
    if (typeof e.path !== 'string' || e.path === '') throw new Error(`exceptions: ${where} sans path`);
    if (e.path.startsWith('/') || e.path.includes('\\') || e.path.split('/').includes('..')) {
      throw new Error(`exceptions: ${where} path "${e.path}" absolu ou avec ".."`);
    }
    if (!Number.isInteger(e.line) || e.line < 1) throw new Error(`exceptions: ${where} line doit être un entier >= 1`);
    if (!Array.isArray(e.tokens) || e.tokens.length === 0 || e.tokens.some((t) => typeof t !== 'string' || t === '')) {
      throw new Error(`exceptions: ${where} tokens doit être un tableau non vide de chaînes`);
    }
    if (typeof e.motif !== 'string' || e.motif.trim() === '') throw new Error(`exceptions: ${where} motif vide`);
    const key = `${e.path}:${e.line}`;
    if (seen.has(key)) throw new Error(`exceptions: ${where} en double (${key})`);
    seen.add(key);
  });
  return data.exceptions;
}

// Confronte les sorties (Map<distRel, texte>) aux exceptions : { uncovered, stale }, triés.
export function checkExceptions(outputs, exceptions, tokens, labData = DEFAULT_LAB_DATA) {
  const covers = (exc, res) => res.tokens.every((t) => exc.tokens.includes(t));
  const residualsByPath = new Map();
  const uncovered = [];
  for (const path of [...outputs.keys()].sort(cmp)) {
    const res = findResiduals(outputs.get(path), tokens, labData);
    residualsByPath.set(path, res);
    for (const r of res) {
      const exc = exceptions.find((e) => e.path === path && e.line === r.line);
      if (!exc || !covers(exc, r)) uncovered.push({ path, line: r.line, tokens: r.tokens });
    }
  }
  const stale = [];
  for (const e of exceptions) {
    if (!outputs.has(e.path)) {
      stale.push({ path: e.path, line: e.line, raison: 'fichier absent' });
      continue;
    }
    const total = outputs.get(e.path).split('\n').length;
    if (e.line > total) {
      stale.push({ path: e.path, line: e.line, raison: 'ligne absente' });
      continue;
    }
    const r = (residualsByPath.get(e.path) || []).find((x) => x.line === e.line);
    if (!r || !e.tokens.every((t) => r.tokens.includes(t))) {
      stale.push({ path: e.path, line: e.line, raison: 'la ligne ne contient plus ses jetons' });
    }
  }
  const order = (a, b) => cmp(a.path, b.path) || a.line - b.line;
  return { uncovered: uncovered.sort(order), stale: stale.sort(order) };
}
