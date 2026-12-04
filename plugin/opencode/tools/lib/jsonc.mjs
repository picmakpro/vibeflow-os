// jsonc.mjs — analyseur JSONC à positions et éditeur préservant (92-05, P92-D-10 « édition préservante »).
// ESM pur, sans dépendance, sans accès disque. Lit commentaires // et /* */ et virgules finales ; modifie une
// valeur ou insère/retire un membre en laissant tout le reste du texte inchangé octet pour octet.

export class JsoncError extends Error {
  constructor(message, line, column) {
    super(`${message} (ligne ${line}, colonne ${column})`);
    this.name = 'JsoncError';
    this.line = line;
    this.column = column;
  }
}

export class JsoncPathError extends Error {
  constructor(message) {
    super(message);
    this.name = 'JsoncPathError';
  }
}

function lineCol(text, pos) {
  let line = 1;
  let last = -1;
  for (let i = 0; i < pos && i < text.length; i++) if (text[i] === '\n') { line++; last = i; }
  return [line, pos - last];
}

const NUM_RE = /-?(?:0|[1-9]\d*)(?:\.\d+)?(?:[eE][+-]?\d+)?/y;

// Rend { value, root } : root = arbre de nœuds {type, start, end, ...} avec positions.
export function parseJsonc(text) {
  let i = text.charCodeAt(0) === 0xfeff ? 1 : 0;
  const fail = (msg, at = i) => { const [l, c] = lineCol(text, at); throw new JsoncError(msg, l, c); };

  function skip() {
    for (;;) {
      const c = text[i];
      if (c === ' ' || c === '\t' || c === '\r' || c === '\n') i++;
      else if (c === '/' && text[i + 1] === '/') { while (i < text.length && text[i] !== '\n') i++; }
      else if (c === '/' && text[i + 1] === '*') {
        const e = text.indexOf('*/', i + 2);
        if (e < 0) fail('commentaire /* non fermé');
        i = e + 2;
      } else return;
    }
  }

  function parseString() {
    const start = i;
    i++;
    for (;;) {
      const c = text[i];
      if (c === undefined || c === '\n') fail('chaîne non terminée', start);
      if (c === '\\') { i += 2; continue; }
      if (c === '"') { i++; break; }
      i++;
    }
    let value;
    try { value = JSON.parse(text.slice(start, i)); } catch { fail('chaîne invalide', start); }
    return { type: 'string', start, end: i, value };
  }

  function parseValue() {
    skip();
    const c = text[i];
    if (c === '{') return parseObject();
    if (c === '[') return parseArray();
    if (c === '"') return parseString();
    if (c === '-' || (c >= '0' && c <= '9')) {
      NUM_RE.lastIndex = i;
      const m = NUM_RE.exec(text);
      if (!m) fail('nombre invalide');
      const start = i;
      i += m[0].length;
      return { type: 'number', start, end: i, value: Number(m[0]) };
    }
    for (const [lit, v] of [['true', true], ['false', false], ['null', null]]) {
      if (text.startsWith(lit, i)) {
        const start = i;
        i += lit.length;
        return { type: lit === 'null' ? 'null' : 'boolean', start, end: i, value: v };
      }
    }
    return fail(c === undefined ? 'fin de texte inattendue, valeur attendue' : `caractère inattendu ${JSON.stringify(c)}`);
  }

  function parseObject() {
    const start = i;
    i++;
    const members = [];
    for (;;) {
      skip();
      if (text[i] === '}') { i++; break; }
      if (text[i] !== '"') fail(text[i] === undefined ? 'accolade non fermée' : 'clé de type chaîne attendue');
      const k = parseString();
      skip();
      if (text[i] !== ':') fail('deux-points attendu');
      i++;
      const value = parseValue();
      const m = { key: k.value, keyStart: k.start, keyEnd: k.end, value, valueEnd: value.end, commaPos: -1 };
      members.push(m);
      skip();
      if (text[i] === ',') { m.commaPos = i; i++; continue; }
      if (text[i] === '}') { i++; break; }
      fail(text[i] === undefined ? 'accolade non fermée' : 'virgule ou accolade fermante attendue');
    }
    return { type: 'object', start, end: i, closePos: i - 1, members };
  }

  function parseArray() {
    const start = i;
    i++;
    const items = [];
    for (;;) {
      skip();
      if (text[i] === ']') { i++; break; }
      if (text[i] === undefined) fail('crochet non fermé');
      items.push(parseValue());
      skip();
      if (text[i] === ',') { i++; continue; }
      if (text[i] === ']') { i++; break; }
      fail(text[i] === undefined ? 'crochet non fermé' : 'virgule ou crochet fermant attendu');
    }
    return { type: 'array', start, end: i, items };
  }

  const root = parseValue();
  skip();
  if (i < text.length) fail('deux valeurs à la suite');
  return { value: toValue(root), root };
}

function toValue(n) {
  if (n.type === 'object') {
    const o = {};
    for (const m of n.members) Object.defineProperty(o, m.key, { value: toValue(m.value), enumerable: true, writable: true, configurable: true });
    return o;
  }
  if (n.type === 'array') return n.items.map(toValue);
  return n.value;
}

export function getAt(text, path) {
  let v = parseJsonc(text).value;
  for (const k of path) {
    if (v === null || typeof v !== 'object' || !Object.prototype.hasOwnProperty.call(v, k)) return undefined;
    v = v[k];
  }
  return v;
}

export function detectIndent(text) {
  const m = /^([ \t]+)\S/m.exec(text);
  return m ? m[1] : '  ';
}

const eolOf = (text) => (text.includes('\r\n') ? '\r\n' : '\n');
const lineStartOf = (text, pos) => text.lastIndexOf('\n', pos - 1) + 1;
const lineIndentOf = (text, pos) => /^[ \t]*/.exec(text.slice(lineStartOf(text, pos)))[0];
const isEol = (text, p) => p >= text.length || text[p] === '\n' || text[p] === '\r';

// Fin du contenu de la ligne à partir de pos : saute espaces, commentaires /* */ d'une ligne et commentaire //.
function lineTail(text, pos) {
  let p = pos;
  for (;;) {
    while (text[p] === ' ' || text[p] === '\t') p++;
    if (text[p] === '/' && text[p + 1] === '*') {
      const e = text.indexOf('*/', p + 2);
      if (e < 0 || text.slice(p, e).includes('\n')) return p;
      p = e + 2;
      continue;
    }
    if (text[p] === '/' && text[p + 1] === '/') { while (!isEol(text, p)) p++; }
    return p;
  }
}

function fmt(value, indent, unit, eol) {
  return JSON.stringify(value, null, unit).split('\n').join(eol + indent);
}

const nest = (path, value) => path.reduceRight((acc, k) => ({ [k]: acc }), value);
const findMember = (obj, key) => { for (let j = obj.members.length - 1; j >= 0; j--) if (obj.members[j].key === key) return obj.members[j]; return null; };
// Ordre d'application : position décroissante ; à position égale, la dernière édition listée d'abord (elle vient plus loin dans le texte).
const apply = (text, edits) => edits.map((e, k) => ({ ...e, k })).sort((a, b) => (b.pos - a.pos) || (b.k - a.k)).reduce((t, e) => t.slice(0, e.pos) + e.ins + t.slice(e.pos + (e.del ?? 0)), text);

function insertMember(text, obj, key, value) {
  const unit = detectIndent(text);
  const eol = eolOf(text);
  const parentIndent = lineIndentOf(text, obj.start);
  const mk = (indent) => `${JSON.stringify(key)}: ${fmt(value, indent, unit, eol)}`;
  if (obj.members.length === 0) {
    const inner = text.slice(obj.start + 1, obj.closePos);
    const indent = parentIndent + unit;
    if (/^\s*$/.test(inner)) return apply(text, [{ pos: obj.start + 1, del: inner.length, ins: `${eol}${indent}${mk(indent)}${eol}${parentIndent}` }]);
    return apply(text, [{ pos: obj.start + 1, ins: `${eol}${indent}${mk(indent)}` }]);
  }
  const last = obj.members[obj.members.length - 1];
  const first = obj.members[0];
  const fs = lineStartOf(text, first.keyStart);
  const indent = /^[ \t]*$/.test(text.slice(fs, first.keyStart)) ? text.slice(fs, first.keyStart) : parentIndent + unit;
  const trailing = last.commaPos >= 0;
  const after = trailing ? last.commaPos + 1 : last.valueEnd;
  const tail = lineTail(text, after);
  const edits = [];
  if (!trailing) edits.push({ pos: last.valueEnd, ins: ',' });
  if (isEol(text, tail)) {
    edits.push({ pos: tail, ins: `${eol}${indent}${mk(indent)}${trailing ? ',' : ''}` });
  } else {
    // objet sur une seule ligne : on ouvre la fin sur une nouvelle ligne si l'espace avant } est blanc
    const gap = text.slice(after, obj.closePos);
    if (/^\s*$/.test(gap)) edits.push({ pos: after, del: gap.length, ins: `${eol}${indent}${mk(indent)}${trailing ? ',' : ''}${eol}${parentIndent}` });
    else edits.push({ pos: after, ins: ` ${mk(indent)}${trailing ? ',' : ''}` });
  }
  return apply(text, edits);
}

export function setAt(text, path, value) {
  if (!Array.isArray(path) || path.length === 0) throw new JsoncPathError('chemin vide');
  let node = parseJsonc(text).root;
  for (let i = 0; i < path.length; i++) {
    if (node.type !== 'object') throw new JsoncPathError(`${i === 0 ? 'racine' : path.slice(0, i).join('.')} : objet attendu, trouvé ${node.type}`);
    const m = findMember(node, path[i]);
    if (!m) return insertMember(text, node, path[i], nest(path.slice(i + 1), value));
    if (i === path.length - 1) {
      const indent = lineIndentOf(text, m.keyStart);
      return apply(text, [{ pos: m.value.start, del: m.value.end - m.value.start, ins: fmt(value, indent, detectIndent(text), eolOf(text)) }]);
    }
    node = m.value;
  }
  throw new JsoncPathError('chemin non résolu');
}

export function unsetAt(text, path) {
  if (!Array.isArray(path) || path.length === 0) throw new JsoncPathError('chemin vide');
  let node = parseJsonc(text).root;
  let m = null;
  for (let i = 0; i < path.length; i++) {
    if (node.type !== 'object') return text;
    m = findMember(node, path[i]);
    if (!m) return text;
    if (i < path.length - 1) node = m.value;
  }
  const idx = node.members.indexOf(m);
  const prev = node.members[idx - 1];
  const edits = [];
  if (m.commaPos < 0 && prev && prev.commaPos >= 0) edits.push({ pos: prev.commaPos, del: 1, ins: '' });
  const ls = lineStartOf(text, m.keyStart);
  const after = m.commaPos >= 0 ? m.commaPos + 1 : m.valueEnd;
  const tail = lineTail(text, after);
  if (/^[ \t]*$/.test(text.slice(ls, m.keyStart)) && isEol(text, tail)) {
    const nl = text.startsWith('\r\n', tail) ? 2 : (tail < text.length ? 1 : 0);
    edits.push({ pos: ls, del: tail + nl - ls, ins: '' });
  } else {
    let e = after;
    while (text[e] === ' ' || text[e] === '\t') e++;
    edits.push({ pos: m.keyStart, del: e - m.keyStart, ins: '' });
  }
  return apply(text, edits);
}
