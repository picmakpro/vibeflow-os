// Composition UNIQUE du plugin V2 (P91-D-01 à P91-D-17). Ordre retenu : les gardes (`execute.before`) et l'environnement des
// shells sont posés AVANT tout enregistrement d'artefact, puis le filtre NUL (`execute.after`), le contexte, la fin de tour, enfin les transforms : une
// erreur d'enregistrement ou une table illisible ne désarme jamais les gardes (une table illisible refuse tout outil).
// Sous V1 / < 2.4 / version absente : rien n'est posé (P91-D-03). Lecture retenue de la tension « aucun hook posé » /
// « laissé en note de contexte » : aucun crochet DE PONT n'est posé, le seul geste est le message de refus (console +
// note de contexte si `session.hook` existe).
import { checkVersion } from "./version.js";
import { makePaths, pluginRootFromUrl } from "./paths.js";
import { createNotes } from "./notes.js";
import { entriesFor, loadBridgeTable } from "./bridge-table.js";
import { createRootResolver } from "./session-root.js";
import { createSessionIndex, resolveIndexDir } from "./session-index.js";
import { installPretool } from "./pretool.js";
import { parseAllowList } from "./tool-policy.js";
import { installShellEnv } from "./shell-env.js";
import { installSanitize } from "./sanitize.js";
import { createSessionStart } from "./session-start.js";
import { installContext } from "./context.js";
import { installIdle } from "./idle.js";
import { installRegistrations } from "./register.js";

export const PLUGIN_ID = "vibeflow-opencode";

export async function setup(ctx, deps = {}) {
  const v = checkVersion(ctx?.app);
  if (!v.ok) {
    console.error(v.message);
    if (typeof ctx?.session?.hook === "function") {
      try {
        ctx.session.hook("context", (event) => {
          event?.system?.push({ type: "text", text: v.message });
        });
      } catch {
        // refus déjà dit sur la console ; jamais d'exception hors de setup
      }
    }
    return;
  }

  const projectDir = ctx.location?.directory ?? process.cwd();
  // `deps.paths` est réservé aux tests (OC-D-24 f) : hors d'un processus de test (NODE_TEST_CONTEXT), il est IGNORÉ et dit —
  // un appelant ne redirige pas les scripts de garde vers un autre dossier.
  const testRun = typeof process.env.NODE_TEST_CONTEXT === "string" && process.env.NODE_TEST_CONTEXT !== "";
  const paths = deps.paths && testRun ? deps.paths : makePaths(pluginRootFromUrl(import.meta.url));
  const options = ctx.options ?? {};
  const bash = options.bash ?? "bash";
  const notes = createNotes();
  const declare = (text) => {
    console.error(text);
    notes.addGlobal(text);
  };

  // Liste explicite d'outils ouverts hors liste blanche (OC-D-24 a) : variable d'environnement du processus OpenCode.
  const allowTools = parseAllowList(process.env.VF_ALLOW_TOOLS);
  if (allowTools.size > 0) declare(`[vf-bridge] VF_ALLOW_TOOLS ouvre sans garde : ${[...allowTools].join(", ")} (limite déclarée).`);

  if (deps.paths && !testRun) declare("[vf-bridge] option de test `deps.paths` ignorée hors d'un processus de test : dist/ du module installé utilisé.");

  let table = { entries: [] };
  let tableError;
  try {
    table = loadBridgeTable(paths.bridgeTable);
    if (!table.entries.some((e) => e.kind === "pretool")) throw new Error("aucune entrée `pretool` : une table sans garde autoriserait tout");
  } catch (err) {
    tableError = err;
    declare(`[vf-bridge] table de pont illisible, tout outil est refusé : ${err.message}`);
  }

  const roots = createRootResolver(ctx);
  let indexDir = null;
  let index;
  try {
    indexDir = resolveIndexDir(projectDir);
    index = createSessionIndex(indexDir);
    index.prune();
  } catch (err) {
    indexDir = null;
    index = { dir: null, prune: () => 0, write: () => { throw err; } };
    declare(`[vf-bridge] index de sessions indisponible, le pont refusera chaque geste : ${err.message}`);
  }

  // 1. gardes PreToolUse (avant tout enregistrement d'artefact)
  try {
    if (typeof ctx.tool?.hook !== "function") throw new Error("ctx.tool.hook indisponible : les gardes PreToolUse ne sont pas posées");
    await installPretool(ctx, { table, tableError, paths, roots, index, notes, options, projectDir, allowTools });
  } catch (err) {
    // refus par défaut à l'installation aussi : sans gardes posées, le plugin ne se charge pas (aucun agent enregistré)
    declare(`[vf-bridge] gardes PreToolUse non posées : ${err.message}`);
    throw new Error(`VF-GARDE [vf-bridge] gardes PreToolUse non posées, plugin non chargé : ${err.message}`);
  }

  // 2. environnement des shells
  try {
    const r = indexDir ? await installShellEnv(ctx, { indexDir, pluginRoot: paths.root }) : { installed: false };
    if (!r.installed) declare("[vf-bridge] crochet shell non posé : VF_SESSIONS_DIR absent, driver-lock.sh refusera acquire et takeover.");
  } catch (err) {
    declare(`[vf-bridge] crochet shell non posé : ${err.message}`);
  }

  // 2b. purge de l'octet NUL des sorties d'outil (F3, OC-D-25 c) — isolée : ce n'est pas une garde
  try {
    const r = await installSanitize(ctx);
    if (!r.installed) declare("[vf-bridge] filtre NUL non posé : ctx.tool.hook indisponible.");
  } catch (err) {
    declare(`[vf-bridge] filtre NUL non posé : ${err.message}`);
  }

  // 3. contexte de démarrage, mémoire d'agent, racine du plugin
  try {
    if (typeof ctx.session?.hook !== "function") throw new Error("ctx.session.hook indisponible");
    const sessionStart = createSessionStart({
      entries: entriesFor(table, "sessionstart"), scriptsDir: paths.scriptsDir, bash, projectDir, pluginRoot: paths.root,
    });
    await installContext(ctx, { roots, index, notes, sessionStart, projectDir, pluginRoot: paths.root, paths, memoryAliases: options.memoryAliases });
  } catch (err) {
    declare(`[vf-bridge] contexte de démarrage non posé : ${err.message}`);
  }

  // 4. gardes de fin de tour
  try {
    if (typeof ctx.session?.hook !== "function") throw new Error("ctx.session.hook indisponible");
    await installIdle(ctx, {
      entries: entriesFor(table, "stop"), scriptsDir: paths.scriptsDir, bash, projectDir, pluginRoot: paths.root,
      roots, notes, timeoutMs: options.guardTimeoutMs,
    });
  } catch (err) {
    declare(`[vf-bridge] gardes de fin non posées : ${err.message}`);
  }

  // 5. artefacts générés (isolé : une erreur n'est jamais propagée)
  try {
    await installRegistrations(ctx, { paths, notes });
  } catch (err) {
    declare(`[vf-bridge] enregistrement des artefacts impossible : ${err.message}`);
  }
}
