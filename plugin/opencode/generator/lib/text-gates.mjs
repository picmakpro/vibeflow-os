// text-gates.mjs — contrôles de texte du gate de forme (fix-90b, OC-D-22) : pures, reçoivent Map<chemin, texte> des .md
// de dist/. Chaque contrôle rend [{ code, path, detail }]. Codes : citation-fichier cascade-ordre dispatch-task
// sonde-claude notation-role.

const lineOf = (t) => t.split('\n');
const isDescription = (l) => /^description:/.test(l); // recopiée octet pour octet (P90-D-05) : hors contrôle

// Citation d'un fichier .md d'agent ou de rôle : le chemin cité doit désigner un fichier présent de dist/.
const PATH_RE = /(?<![A-Za-z0-9_./-])((?:[A-Za-z0-9_.${}-]+\/)*)([A-Za-z0-9_-]+)\.md(?![A-Za-z0-9_-])/g;
export function checkCitations(texts, files, ids) {
  const out = [];
  const idSet = new Set([...ids, 'AGENT']);
  for (const [p, t] of texts) {
    lineOf(t).forEach((l, i) => {
      for (const m of l.matchAll(PATH_RE)) {
        if (!idSet.has(m[2])) continue;
        let cited = `${m[1]}${m[2]}.md`.replace(/^\$\{VF_OPENCODE_ROOT\}\/dist\//, '').replace(/^\.\//, '');
        if (cited.startsWith('.claude/') || cited.startsWith('plugin/')) {
          if (!cited.startsWith('plugin/')) continue;
        }
        const ok = [cited, `agents/${cited}`, `references/${cited}`, `commands/${cited}`].some((c) => files.has(c));
        if (!ok) out.push({ code: 'citation-fichier', path: p, detail: `ligne ${i + 1} : « ${m[0]} » ne désigne aucun fichier de dist/ (les rôles se lisent sous references/opencode-roles/)` });
      }
    });
  }
  return out;
}

// Cascade $S : dans un groupe de lignes voisines qui citent au moins deux dossiers de scripts, le premier est dist/scripts.
const CAND = /(\.\/\.claude\/scripts|\$HOME\/\.config\/opencode\/scripts|\$\{VF_OPENCODE_ROOT\}\/dist\/scripts)(?:\/(?![A-Za-z0-9_.-])|(?![A-Za-z0-9_/.-]))/g;
const DIST_FIRST = '${VF_OPENCODE_ROOT}/dist/scripts';
export function checkCascadeOrder(texts) {
  const out = [];
  for (const [p, t] of texts) {
    const ls = lineOf(t);
    const hit = ls.map((l) => [...l.matchAll(CAND)].map((m) => m[1]));
    let i = 0;
    while (i < ls.length) {
      if (hit[i].length === 0) { i += 1; continue; }
      const start = i;
      const seq = [...hit[i]];
      let last = i;
      for (let j = i + 1; j < ls.length && j <= last + 2; j += 1) {
        if (hit[j].length > 0) { seq.push(...hit[j]); last = j; }
      }
      if (new Set(seq).size >= 2 && seq[0] !== DIST_FIRST) {
        out.push({ code: 'cascade-ordre', path: p, detail: `ligne ${start + 1} : cascade de scripts qui commence par « ${seq[0]} » au lieu de ${DIST_FIRST} (OC-D-22 b)` });
      }
      i = last + 1;
    }
  }
  return out;
}

// Task comme outil de dispatch (le primaire et les sous-agents lancent un `subagent`).
const TASK_RE = /(?:(?<=\(|\ben |plusieurs |\bsans |\bpas |sous-agent |\baucun |\bmodèle )Task(?![A-Za-z(])|(?<!, )`Task`(?!,))/;
export function checkDispatchTask(texts) {
  const out = [];
  for (const [p, t] of texts) {
    lineOf(t).forEach((l, i) => {
      if (!isDescription(l) && TASK_RE.test(l)) out.push({ code: 'dispatch-task', path: p, detail: `ligne ${i + 1} : « Task » cité comme outil de dispatch (l'outil s'appelle subagent)` });
    });
  }
  return out;
}

// Restes de la sonde de profondeur de Claude Code (S2) et notation doublée du rôle composé (S5).
const PROBE_RE = /ToolSearch|select:Agent|outil\s+`?Agent`?\s+figure/;
const NOTATION_RE = /(?<![A-Za-z0-9_-])`?vibeflow`?\s+ou\s+`?vibeflow`?(?![A-Za-z0-9_/-])/;
export function checkClaudeProbes(texts) {
  const out = [];
  for (const [p, t] of texts) {
    lineOf(t).forEach((l, i) => {
      if (PROBE_RE.test(l)) out.push({ code: 'sonde-claude', path: p, detail: `ligne ${i + 1} : sonde ou outil de Claude Code (ToolSearch, select:Agent, « outil Agent figure ») : sous OpenCode l'outil est subagent` });
      if (NOTATION_RE.test(l)) out.push({ code: 'notation-role', path: p, detail: `ligne ${i + 1} : « vibeflow ou vibeflow » : quatre notations distinctes (vibeflow/head, vibeflow/dev-manager, vibeflow/design-head, vibeflow/design-manager)` });
    });
  }
  return out;
}
