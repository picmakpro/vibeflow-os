// skills.mjs — conversion des skills (17, dossier généré = `name` du frontmatter) et contrat commun de
// conversion d'un fichier Markdown (P90-D-01, P90-D-06, P90-D-07 amendé A-10, P90-D-17). Pure : reçoit
// l'instantané `Map<rel, {bytes, executable}>`, ne lit pas le disque.
//
// Convention des lignes d'exception (A-07) : numéros de ligne base 1 du fichier GÉNÉRÉ ; une ligne du
// frontmatter recopié brut est une simple déclaration admise ; une ligne d'un bloc inséré lève.

import { splitFrontmatter, fieldValue } from './frontmatter.mjs';
import { rewriteText, needsNotice, assembleDocument } from './rewrite.mjs';

function cmp(a, b) {
  return a < b ? -1 : a > b ? 1 : 0;
}

const SKILL_ID_RE = /^[a-z0-9][a-z0-9-]*$/;

export function hasFrontmatter(text) {
  const lines = text.split('\n');
  return lines[0] === '---' && /^[A-Za-z0-9_-]+:/.test(lines[1] || '') && lines.indexOf('---', 1) > 0;
}

// Contrat commun : frontmatter (brut, ou fourni) + blocs insérés + corps réécrit. Rend le texte généré.
// opts : { text, distPath, rewriter, noticeTriggers, noticeText, engineText, exceptionLines, frontmatterLines }
export function convertMarkdown(opts) {
  const { text, distPath, rewriter, noticeTriggers = [], noticeText = '', engineText = '', exceptionLines = [] } = opts;
  let fmLines = [];
  let body = text;
  if (opts.frontmatterLines) {
    fmLines = opts.frontmatterLines;
    body = hasFrontmatter(text) ? splitFrontmatter(text).body : text;
  } else if (hasFrontmatter(text)) {
    const p = splitFrontmatter(text);
    fmLines = ['---', ...p.fmLines, '---'];
    body = p.body;
  }
  const blocks = [];
  if (noticeText && needsNotice(text, noticeTriggers)) blocks.push(noticeText.trim());
  if (engineText) blocks.push(engineText.trim());
  const headerLines = fmLines.length + blocks.reduce((n, b) => n + b.split('\n').length + 1, 0);
  const bodyLines = body.split('\n').length;
  const prot = new Set();
  for (const L of exceptionLines) {
    if (L <= fmLines.length && !opts.frontmatterLines) continue; // ligne recopiée brute : déclaration admise
    const idx = L - headerLines - 1;
    if (idx < 0 || idx >= bodyLines) throw new Error(`skills: exception hors corps (${distPath}:${L})`);
    prot.add(idx);
  }
  return assembleDocument({ frontmatter: fmLines.join('\n'), blocks, body: rewriteText(body, rewriter, prot) });
}

const under = (rel, prefix) => rel.startsWith(prefix);

// Découvre les skills : un SKILL.md racine (modules et dossiers du périmètre) ou <module>/skills/<x>/SKILL.md.
// Rend [{ id, skillFile, sourceDir, renamedFrom, annexes }] trié par id.
export function planSkills(snapshot, perimeter) {
  const roots = [...new Set([...perimeter.modules, ...perimeter.extraDirs])];
  const entries = [];
  for (const rel of snapshot.keys()) {
    const parts = rel.split('/');
    let sourceDir = null;
    let rootSkill = false;
    if (parts.length === 2 && parts[1] === 'SKILL.md' && roots.includes(parts[0])) {
      sourceDir = parts[0];
      rootSkill = true;
    } else if (parts.length === 4 && parts[1] === 'skills' && parts[3] === 'SKILL.md') {
      sourceDir = `${parts[0]}/skills/${parts[2]}`;
    } else continue;
    const name = fieldValue(splitFrontmatter(snapshot.get(rel).bytes.toString('utf8')), 'name');
    if (typeof name !== 'string' || !SKILL_ID_RE.test(name)) {
      throw new Error(`skills: name invalide "${name}" (${rel})`);
    }
    const folder = sourceDir.split('/').pop();
    const annexes = [];
    for (const f of snapshot.keys()) {
      if (f === rel) continue;
      if (rootSkill) {
        if (under(f, `${sourceDir}/references/`) || under(f, `${sourceDir}/config/`)) annexes.push(f);
      } else if (under(f, `${sourceDir}/`)) annexes.push(f);
    }
    entries.push({ id: name, skillFile: rel, sourceDir, renamedFrom: folder !== name ? folder : null, annexes: annexes.sort(cmp) });
  }
  const seen = new Map();
  for (const e of entries) {
    if (seen.has(e.id)) throw new Error(`skills: identifiant "${e.id}" en collision (${seen.get(e.id)}, ${e.skillFile})`);
    seen.set(e.id, e.skillFile);
  }
  const expected = perimeter.expected.skills;
  if (entries.length !== expected) throw new Error(`skills: ${entries.length} skills trouvés, ${expected} attendus`);
  return entries.sort((a, b) => cmp(a.id, b.id));
}

// Convertit un skill : { files: Map<'skills/<id>/…', {bytes, executable}>, digest, registry }.
// opts : { rewriter, noticeTriggers, noticeText, engineNoticeText, engineNoticeSkills, exceptionLinesByPath }
export function convertSkill(entry, snapshot, opts) {
  const files = new Map();
  const byPath = opts.exceptionLinesByPath || {};
  const engine = (opts.engineNoticeSkills || []).includes(entry.id);
  const emit = (srcRel, distRel, isSkillFile) => {
    const f = snapshot.get(srcRel);
    if (!srcRel.endsWith('.md')) {
      files.set(distRel, { bytes: Buffer.from(f.bytes), executable: f.executable });
      return;
    }
    const text = convertMarkdown({
      text: f.bytes.toString('utf8'),
      distPath: distRel,
      rewriter: opts.rewriter,
      noticeTriggers: opts.noticeTriggers,
      noticeText: opts.noticeText,
      engineText: isSkillFile && engine ? opts.engineNoticeText : '',
      exceptionLines: byPath[distRel] || [],
    });
    files.set(distRel, { bytes: Buffer.from(text, 'utf8'), executable: f.executable });
  };
  const prefix = `${entry.sourceDir}/`;
  emit(entry.skillFile, `skills/${entry.id}/SKILL.md`, true);
  for (const a of entry.annexes) emit(a, `skills/${entry.id}/${a.slice(prefix.length)}`, false);
  const digest = [
    { field: 'name', status: 'PRESERVED', note: entry.renamedFrom ? `dossier source ${entry.renamedFrom} renommé en ${entry.id}` : '' },
    { field: 'description', status: 'PRESERVED', note: '' },
    { field: 'vf-invocation', status: 'PRESERVED', note: '' },
  ];
  return { files, digest, registry: { source: entry.skillFile, target: `skills/${entry.id}/SKILL.md`, renamedFrom: entry.renamedFrom } };
}

// Contrôle de forme d'un SKILL.md généré : skill-lignes (> 500), skill-nom (name ≠ dossier).
export function checkSkillForm(path, text) {
  const out = [];
  const n = text.split('\n').length - (text.endsWith('\n') ? 1 : 0);
  if (n > 500) out.push({ code: 'skill-lignes', detail: `${path} : ${n} lignes > 500` });
  const m = /^skills\/([^/]+)\/SKILL\.md$/.exec(path);
  if (m && hasFrontmatter(text)) {
    const name = fieldValue(splitFrontmatter(text), 'name');
    if (name !== m[1]) out.push({ code: 'skill-nom', detail: `${path} : name "${name}" ≠ dossier "${m[1]}"` });
  }
  return out;
}
