// frontmatter.mjs — découpe du frontmatter d'un artefact source (agent, skill, commande), avec les
// lignes BRUTES conservées. Rôle : la `description` d'un artefact doit être recopiée octet pour octet
// vers l'artefact généré (P90-D-05), jamais reformatée : on garde donc `raw`, la ou les lignes source
// exactes de chaque clé, guillemets compris.
//
// Pure : entrée = texte, sortie = structure, aucune lecture disque, zéro dépendance (patron
// plugin/_internal/runtime-adapter/agent-to-codex.mjs). Le décompte de lignes reste exact : le corps
// n'est jamais rogné.

const KEY_RE = /^([A-Za-z0-9_-]+):(.*)$/;
const BLOCK_SCALAR_RE = /^([>|])([+-]?)\d*\s*$/;

function unquote(v) {
  if (v.length >= 2) {
    const a = v[0];
    const z = v[v.length - 1];
    if ((a === '"' && z === '"') || (a === "'" && z === "'")) return v.slice(1, -1);
  }
  return v;
}

// Découpe `text` en frontmatter + corps.
// Rend { fmLines, body, bodyStartLine, fields, order } :
//   fmLines       lignes du frontmatter (hors les deux `---`)
//   body          texte après le `---` fermant (jamais rogné)
//   bodyStartLine numéro (base 1) de la première ligne du corps dans le texte d'origine
//   fields[key]   { raw, value, line, block, extra } — raw = lignes source exactes (clé comprise),
//                 value = scalaire dé-guillemeté, ou tableau pour une liste bloc `- item`
//                 (lignes `#` ignorées), line = numéro base 1, block = scalaire bloc `>`/`|`,
//                 extra = lignes suivantes appartenant à la clé
//   order         clés dans l'ordre source
export function splitFrontmatter(text) {
  const lines = text.split('\n');
  if (lines[0] !== '---') {
    throw new Error('frontmatter: frontmatter absent (la première ligne doit être ---)');
  }
  let close = -1;
  for (let i = 1; i < lines.length; i += 1) {
    if (lines[i] === '---') {
      close = i;
      break;
    }
  }
  if (close === -1) {
    throw new Error('frontmatter: frontmatter non fermé (aucune ligne --- fermante)');
  }
  const fmLines = lines.slice(1, close);
  const body = lines.slice(close + 1).join('\n');
  const bodyStartLine = close + 2;

  const fields = {};
  const order = [];
  let i = 0;
  while (i < fmLines.length) {
    const m = KEY_RE.exec(fmLines[i]);
    if (!m) {
      i += 1;
      continue;
    }
    const key = m[1];
    const rest = m[2].trim();
    const startIdx = i;
    let j = i + 1;
    while (j < fmLines.length && !KEY_RE.exec(fmLines[j])) j += 1;
    const extra = fmLines.slice(startIdx + 1, j);
    const rawLines = fmLines.slice(startIdx, j);
    let value;
    let block = false;
    if (rest === '') {
      const items = [];
      for (const l of extra) {
        const t = l.trim();
        if (t === '' || t.startsWith('#')) continue;
        if (t.startsWith('- ')) items.push(unquote(t.slice(2).trim()));
        else if (t === '-') items.push('');
      }
      value = items;
    } else if (BLOCK_SCALAR_RE.test(rest)) {
      block = true;
      value = extra.map((l) => l.trim()).join('\n');
    } else {
      value = unquote(rest);
    }
    fields[key] = {
      raw: rawLines.join('\n'),
      value,
      line: startIdx + 2,
      block,
      extra,
    };
    order.push(key);
    i = j;
  }
  return { fmLines, body, bodyStartLine, fields, order };
}

// Ligne `description:` source, octet pour octet. Lève si la description est absente, en scalaire
// bloc, ou si une ligne indentée de continuation la suit (P90-D-05).
export function rawDescriptionLine(parsed, label) {
  const f = parsed.fields.description;
  const fail = () => {
    throw new Error(`frontmatter: description absente ou pas sur une seule ligne (${label})`);
  };
  if (!f || f.block) fail();
  if (typeof f.value !== 'string' || f.value === '') fail();
  for (const l of f.extra) {
    if (l.trim() !== '') fail();
  }
  return f.raw.split('\n')[0];
}

// Valeur d'une clé (chaîne ou tableau), ou null si absente.
export function fieldValue(parsed, key) {
  const f = parsed.fields[key];
  return f === undefined ? null : f.value;
}
