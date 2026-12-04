// Mutants des confinements et plafonds (OC-D-24 c, e, f) : index de sessions, mémoire d'agent, notes, idle, deps.paths, hooks attendus.
import test from "node:test";
import assert from "node:assert/strict";
import { reportKill, runMutant } from "./helpers/mutate.mjs";

const killed = (name, args) =>
  test(`mutant ${name} tué`, async (t) => {
    const r = await runMutant(args);
    reportKill(t, name, r, assert);
  });
const IDX = { file: "lib/session-index.js", testFile: "session-index.test.mjs" };

killed("N3 réécriture après élagage : l'entrée absente est tenue pour écrite", {
  ...IDX,
  from: 'if (cur.kind === "file" && cur.text === want) return false;',
  to: 'if ((cur.kind === "file" && cur.text === want) || cur.absent) return false;',
});
killed("S2 contenu non comparé (existence seule)", {
  ...IDX,
  from: 'if (cur.kind === "file" && cur.text === want) return false;',
  to: 'if (cur.kind === "file") return false;',
});
killed("S3 mode de groupe ou des autres toléré", {
  ...IDX,
  from: "if ((st.mode & 0o022) !== 0) {",
  to: "if (false) {",
});
killed("S4 dossier d'index lien symbolique toléré", {
  ...IDX,
  from: 'if (!st.isDirectory()) throw new SessionIndexError(`${dir} n\'est pas un dossier (lien symbolique ou fichier), index refusé`);',
  to: "",
});
killed("S5 propriétaire du dossier non contrôlé", {
  ...IDX,
  from: 'if (typeof process.getuid === "function" && st.uid !== process.getuid()) {',
  to: "if (false) {",
});
killed("S6 entrée non régulière : ni refus anticipé ni lstat avant le rename", {
  ...IDX,
  from: `      if (cur.kind === "other") throw new SessionIndexError(\`entrée \${sessionID} n'est ni un fichier régulier ni un lien : réécriture refusée\`);
      const tmp = path.join(dir, \`.\${sessionID}.\${process.pid}.\${randomBytes(4).toString("hex")}.tmp\`);
      writeFileSync(tmp, want, { mode: 0o600, flag: "wx" });
      try {
        // lstat juste avant le rename : l'entrée a pu devenir un dossier entre-temps (rename sur un dossier : échec, jamais suivi)
        const again = readEntry(final);
        if (again === null || again.kind === "other") throw new SessionIndexError(\`entrée \${sessionID} changée de nature pendant l'écriture, refusée\`);
        renameSync(tmp, final);`,
  to: `      const tmp = path.join(dir, \`.\${sessionID}.\${process.pid}.\${randomBytes(4).toString("hex")}.tmp\`);
      writeFileSync(tmp, want, { mode: 0o600, flag: "wx" });
      try {
        renameSync(tmp, final);`,
});
killed("S7 dossier non revérifié à chaque écriture", {
  ...IDX,
  from: "      assertPrivateDir(dir);\n      const final",
  to: "      const final",
});
killed("N8 index indisponible : le pont n'échoue plus à l'écriture", {
  file: "lib/plugin.js", testFile: "e2e.test.mjs",
  from: "index = { dir: null, prune: () => 0, write: () => { throw err; } };",
  to: "index = { dir: null, prune: () => 0, write: () => false };",
});
killed("M1 mémoire : liens de dossier non détectés (realpath non comparé)", {
  file: "lib/memory.js", testFile: "memory.test.mjs",
  from: "if (realpathSync(file) !== expected) return null;",
  to: "",
});
killed("M2 mémoire : plafond en caractères retiré", {
  file: "lib/memory.js", testFile: "memory.test.mjs",
  from: "if (text.length > maxChars) {",
  to: "if (false) {",
});
killed("M3 mémoire : perte de caractères non déclarée", {
  file: "lib/memory.js", testFile: "memory.test.mjs",
  from: 'charLoss = `\\n[… ${got.complete ? lost : `au moins ${lost}`} caractères non injectés — limite de ${maxChars} caractères par fichier]`;',
  to: 'charLoss = "";',
});
killed("F1 notes : texte non plafonné", {
  file: "lib/notes.js", testFile: "plafonds.test.mjs",
  from: "list.push(capText(text));",
  to: "list.push(String(text));",
});
killed("F2 notes : nombre non plafonné", {
  file: "lib/notes.js", testFile: "plafonds.test.mjs",
  from: "if (list.length > MAX_NOTES) list.splice(0, list.length - MAX_NOTES);",
  to: "",
});
killed("F3 idle : violation non plafonnée", {
  file: "lib/idle.js", testFile: "idle.test.mjs",
  from: "return { violation: capText(`[${entry.script}] ${msg}`, MAX_VIOLATION_CHARS) };",
  to: "return { violation: `[${entry.script}] ${msg}` };",
});
killed("F4 idle : relance entière non plafonnée", {
  file: "lib/idle.js", testFile: "idle.test.mjs",
  from: 'text: capText(`${RELAUNCH_HEADER}\\n${violations.join("\\n")}`, MAX_RELAUNCH_CHARS)',
  to: 'text: `${RELAUNCH_HEADER}\\n${violations.join("\\n")}`',
});
killed("F5 idle : tout fond (descendants compris) retient les gardes", {
  file: "lib/idle.js", testFile: "idle.test.mjs",
  from: "event.background.some((entry) => entry?.sessionID === root)",
  to: "event.background.length > 0",
});
killed("F6 idle : aucun fond ne retient plus les gardes", {
  file: "lib/idle.js", testFile: "idle.test.mjs",
  from: "event.background.some((entry) => entry?.sessionID === root)",
  to: "false",
});
killed("F7 idle : enregistrement du hook non attendu", {
  file: "lib/idle.js", testFile: "idle.test.mjs",
  from: '    await ctx.session.hook("experimental.idle", handler);',
  to: '    ctx.session.hook("experimental.idle", handler);',
});
killed("F8 execute.before : enregistrement non attendu", {
  file: "lib/pretool.js", testFile: "plafonds.test.mjs",
  from: '  await ctx.tool.hook("execute.before", async (event) => {',
  to: '  ctx.tool.hook("execute.before", async (event) => {',
});
killed("F9 deps.paths honoré hors d'un processus de test", {
  file: "lib/plugin.js", testFile: "plafonds.test.mjs",
  from: "const paths = deps.paths && testRun ? deps.paths : makePaths(pluginRootFromUrl(import.meta.url));",
  to: "const paths = deps.paths ? deps.paths : makePaths(pluginRootFromUrl(import.meta.url));",
});
killed("F10 contexte : enregistrement du hook non attendu", {
  file: "lib/context.js", testFile: "plafonds.test.mjs",
  from: '  await ctx.session.hook("context", async (event) => {',
  to: '  ctx.session.hook("context", async (event) => {',
});
killed("F11 crochet shell : enregistrement non attendu", {
  file: "lib/shell-env.js", testFile: "plafonds.test.mjs",
  from: '  await ctx.shell.hook("create.before", (event) => {',
  to: '  ctx.shell.hook("create.before", (event) => {',
});
