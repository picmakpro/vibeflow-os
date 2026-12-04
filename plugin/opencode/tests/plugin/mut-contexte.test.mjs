// Mutants du contexte, de la mémoire et des gardes de fin (OCED-19) : chaque garde de lib/session-start.js, lib/memory.js,
// lib/context.js et lib/idle.js est tuée par un mutant rouge. Un mutant qui survit est un échec.
import test from "node:test";
import assert from "node:assert/strict";
import { reportKill, runMutant } from "./helpers/mutate.mjs";

const killed = (name, file, testFile, from, to) =>
  test(`mutant ${name} tué`, async (t) => {
    const r = await runMutant({ file: `lib/${file}`, testFile, from, to });
    reportKill(t, name, r, assert);
  });

const SS = "session-start.js";
const SST = "session-start.test.mjs";

// --- contexte de démarrage et mémoire ---
killed("(a) concurrence illimitée", SS, SST,
  "const n = Math.max(1, Math.min(concurrency, list.length));", "const n = Math.max(1, list.length);");
killed("(b) cache contourné", SS, "context.test.mjs",
  "if (!cache.has(root)) {", "if (true) {");
killed("(b') cache contourné (même promesse)", SS, SST,
  "if (!cache.has(root)) {", "if (true) {");
killed("(c) l'enfant reçoit le bloc de démarrage", "context.js", "context.test.mjs",
  "if (event.sessionID === root) {", "if (true) {");
killed("(d) plafond retiré", SS, SST,
  "if (block.length <= capChars) return block;", "return block;");
killed("(e) ligne d'échec du délai supprimée", SS, SST,
  "if (res.status === \"timeout\") return fail(`délai de ${timeoutMs} ms dépassé`);", "");
killed("(f) sorties dans l'ordre d'achèvement", SS, SST,
  "results[i] = await runEntry(list[i], root);",
  "const out = await runEntry(list[i], root);\n        results[results.filter((r) => r !== null).length] = out;");
killed("(g) tolerant ignoré", SS, SST,
  "if (res.code !== 0 && !entry.tolerant) {", "if (res.code !== 0) {");
killed("(h) limite 200 → 201", "memory.js", "memory.test.mjs",
  "const MAX_LINES = 200;", "const MAX_LINES = 201;");
killed("(i) ligne de perte retirée", "memory.js", "memory.test.mjs",
  "if (lines.length > maxLines) body +=", "if (false) body +=");
killed("(j) un des quatre rôles retiré de l'alias vibeflow", "memory.js", "memory.test.mjs",
  "\"vibeflow-design\", \"vf-design-manager\"]", "\"vibeflow-design\"]");
killed("(k) validation de l'id retirée", "memory.js", "memory.test.mjs",
  "const validId = (id) => typeof id === \"string\" && ID_RE.test(id) && !id.includes(\"..\") && id !== \".\";",
  "const validId = (id) => typeof id === \"string\";");
killed("(k') classe de caractères de l'id retirée", "memory.js", "memory.test.mjs",
  "&& ID_RE.test(id) &&", "&&");
killed("(k'') refus de `..` retiré", "memory.js", "memory.test.mjs",
  " && !id.includes(\"..\")", "");
killed("(k''') refus de `.` retiré", "memory.js", "memory.test.mjs",
  " && id !== \".\"", "");
killed("(k4) alias non tableau accepté (Array.isArray retiré)", "memory.js", "memory.test.mjs",
  "Array.isArray(effective[agentId])", "effective[agentId]");

// --- racine du plugin (OC-D-21) ---
killed("(u) ligne VF_OPENCODE_ROOT retirée", "context.js", "context.test.mjs",
  "push(rootLine);\n", "");
killed("(u') ligne réservée à la première requête", "context.js", "context.test.mjs",
  "push(rootLine);\n", "if (!globalThis.__vfRootLineSeen) { globalThis.__vfRootLineSeen = true; push(rootLine); }\n");
killed("(u'') ligne réservée à la racine", "context.js", "context.test.mjs",
  "push(rootLine);\n", "if (event.sessionID === \"R\") push(rootLine);\n");
killed("(u''') chemin non absolu", "context.js", "context.test.mjs",
  "`VF_OPENCODE_ROOT=${pluginRoot}`,", "`VF_OPENCODE_ROOT=${String(pluginRoot).split(\"/\").pop()}`,");
killed("(u'''') consigne de substitution retirée", "context.js", "context.test.mjs",
  "à l'outil de lecture", "à l'outil");
killed("(z) index de session non écrit", "context.js", "context.test.mjs",
  "index.write(event.sessionID, root);", "");

// --- gardes de fin ---
const ID = "idle.js";
const IDT = "idle.test.mjs";
killed("(l) enfants non filtrés", ID, IDT,
  "if (event.sessionID !== root) return;", "");
killed("(m) background ignoré", ID, IDT,
  "if (Array.isArray(event.background) && event.background.some((entry) => entry?.sessionID === root)) return;", "");
killed("(n) contrôle du compteur retiré", ID, IDT,
  "if (launched.has(root)) return;", "");
killed("(o) incrément déplacé après synthetic", ID, IDT,
  "launched.add(root); // avant l'appel\n      try {\n        await ctx.session.synthetic(payload);\n      } catch (err) {",
  "try {\n        await ctx.session.synthetic(payload);\n        launched.add(root);\n      } catch (err) {");
killed("(p) stop_hook_active: true", ID, IDT,
  "stop_hook_active: false", "stop_hook_active: true");
killed("(q) erreur de garde traitée comme violation", ID, IDT,
  "if (res.code === 2) {", "if (res.code !== 0) {");
killed("(r) verrou « en cours » retiré", ID, IDT,
  "if (running.has(root)) return;", "");
killed("(s) phrase de dégradation retirée", ID, IDT,
  "la fin de tour n'est pas bloquée sous OpenCode ; une seule relance", "relance");
killed("(t) note d'indisponibilité retirée", ID, IDT,
  "notes.addGlobal(IDLE_UNAVAILABLE_NOTE);", "");
