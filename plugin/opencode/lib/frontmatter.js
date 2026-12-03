// Analyseur de frontmatter BORNÉ au sous-ensemble émis par la Phase 90 (P91-D-02) :
// scalaires, listes de scalaires, liste d'objets à clés scalaires. Toute autre forme YAML lève FrontmatterError.
// Une valeur simple est rendue telle quelle (bords blancs retirés, rien d'autre) : la description source est recopiée
// octet pour octet par la Phase 90, ne pas « nettoyer ».

export class FrontmatterError extends Error {
  constructor(message, { file, line } = {}) {
    super(`frontmatter ${file ?? "<texte>"} ligne ${line ?? "?"} : ${message}`);
    this.name = "FrontmatterError";
    this.file = file;
    this.line = line;
  }
}

const KEY = /^([A-Za-z_][A-Za-z0-9_.-]*):(?:[ \t]+(.*))?$/;
const ESC = { '"': '"', "\\": "\\", n: "\n", t: "\t", r: "\r", "/": "/", 0: "\0" };

function scalar(raw, fail) {
  const v = raw.trim();
  if (v === "") return "";
  const c = v[0];
  if (c === "|" || c === ">") fail("scalaire de bloc (| ou >) non supporté");
  if (c === "[" || c === "{") fail("collection en ligne ([…] ou {…}) non supportée");
  if (c === "&") fail("ancre YAML non supportée");
  if (c === "*") fail("alias YAML non supporté (une valeur « * » se double-quote)");
  if (c === "!") fail("étiquette YAML non supportée");
  if (c === '"') {
    let out = "";
    for (let i = 1; i < v.length; i++) {
      const ch = v[i];
      if (ch === "\\") {
        const n = v[i + 1];
        if (n === "u") {
          const h = v.slice(i + 2, i + 6);
          if (!/^[0-9a-fA-F]{4}$/.test(h)) fail("échappement \\u invalide");
          out += String.fromCharCode(parseInt(h, 16));
          i += 5;
        } else if (n in ESC) { out += ESC[n]; i += 1; }
        else fail(`échappement inconnu \\${n ?? ""}`);
      } else if (ch === '"') {
        if (v.slice(i + 1).trim() !== "") fail("texte après le guillemet fermant");
        return out;
      } else out += ch;
    }
    return fail("chaîne entre guillemets non fermée");
  }
  if (c === "'") {
    let out = "";
    for (let i = 1; i < v.length; i++) {
      if (v[i] === "'") {
        if (v[i + 1] === "'") { out += "'"; i += 1; continue; }
        if (v.slice(i + 1).trim() !== "") fail("texte après l'apostrophe fermante");
        return out;
      }
      out += v[i];
    }
    return fail("chaîne entre apostrophes non fermée");
  }
  if (v === "true") return true;
  if (v === "false") return false;
  if (/^-?\d+$/.test(v)) return Number(v);
  return v;
}

export function parseFrontmatter(text, { file } = {}) {
  const src = String(text).replace(/^\uFEFF/, "").replace(/\r\n/g, "\n");
  if (!src.startsWith("---\n")) return { data: {}, body: src };
  const lines = src.split("\n");
  let close = -1;
  for (let i = 1; i < lines.length; i++) if (lines[i] === "---") { close = i; break; }
  if (close < 0) throw new FrontmatterError("délimiteur fermant `---` absent", { file, line: 1 });
  const body = lines.slice(close + 1).join("\n");
  const data = {};
  const failAt = (n) => (msg) => { throw new FrontmatterError(msg, { file, line: n }); };

  let i = 1;
  const blank = (s) => s.trim() === "" || s.trim().startsWith("#");
  while (i < close) {
    const line = lines[i];
    const n = i + 1;
    if (blank(line)) { i++; continue; }
    const fail = failAt(n);
    if (/^\s/.test(line)) fail("indentation inattendue (imbrication non supportée)");
    const m = KEY.exec(line);
    if (!m) fail("ligne non reconnue (attendu `clé: valeur`)");
    const key = m[1];
    if (Object.prototype.hasOwnProperty.call(data, key)) fail(`clé dupliquée « ${key} »`);
    if (m[2] !== undefined && m[2].trim() !== "") { data[key] = scalar(m[2], fail); i++; continue; }
    // bloc enfant : liste
    let j = i + 1;
    while (j < close && blank(lines[j])) j++;
    if (j >= close || !/^ +- /.test(lines[j]) && !/^ +-$/.test(lines[j])) { data[key] = ""; i++; continue; }
    const list = [];
    let kind = null;
    let cur = null;
    for (; j < close; j++) {
      const l = lines[j];
      const ln = j + 1;
      const f = failAt(ln);
      if (blank(l)) continue;
      if (!/^ /.test(l)) break; // clé suivante
      const item = /^ {2}- (.*)$/.exec(l);
      if (item) {
        const rest = item[1];
        const km = /^([A-Za-z_][A-Za-z0-9_.-]*):(?:[ \t]+(.*))?$/.exec(rest);
        const isObj = km && !/^["']/.test(rest);
        if (isObj) {
          if (kind === "scalar") f("liste mêlant scalaires et objets");
          kind = "object";
          cur = {};
          list.push(cur);
          if (km[2] === undefined || km[2].trim() === "") f("valeur imbriquée dans un objet de liste non supportée");
          cur[km[1]] = scalar(km[2], f);
        } else {
          if (kind === "object") f("liste mêlant scalaires et objets");
          kind = "scalar";
          cur = null;
          list.push(scalar(rest, f));
        }
        continue;
      }
      const cont = /^ {4}([A-Za-z_][A-Za-z0-9_.-]*):(?:[ \t]+(.*))?$/.exec(l);
      if (cont && kind === "object" && cur) {
        if (Object.prototype.hasOwnProperty.call(cur, cont[1])) f(`clé dupliquée « ${cont[1]} » dans l'objet`);
        if (cont[2] === undefined || cont[2].trim() === "") f("valeur imbriquée dans un objet de liste non supportée");
        cur[cont[1]] = scalar(cont[2], f);
        continue;
      }
      f("indentation imbriquée au-delà d'un objet de liste non supportée");
    }
    data[key] = list;
    i = j;
  }
  return { data, body };
}
