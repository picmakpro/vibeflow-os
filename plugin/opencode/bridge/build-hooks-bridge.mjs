// Générateur de la table de pont des hooks de la fermeture `dev-audite` (P91-D-07, P91-D-14).
// Lit les hooks/hooks.json des modules, produit bridge/hooks-bridge.json (committé) ; `--check` compare octet pour octet.
// Placeholders {{VF_SCRIPTS}} / {{VF_BASH}} conservés : résolus à l'exécution par lib/paths.js#resolveCommand.
import { spawnSync } from "node:child_process";
import { existsSync, readFileSync, realpathSync, writeFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

export const GENERATOR = "plugin/opencode/bridge/build-hooks-bridge.mjs";
export const PRESET = "dev-audite";

const KINDS = { PreToolUse: "pretool", SessionStart: "sessionstart", Stop: "stop" };
const UNBRIDGED = {
  PostToolUse: "PostToolUse non ponté en v1 (P91-D-14) : hors OCED-11 à OCED-19, non bloquant ; son absence dégrade la réindexation, pas la discipline.",
  UserPromptSubmit: "UserPromptSubmit non ponté en v1 (P91-D-14) : hors OCED-11 à OCED-19, non bloquant ; son absence dégrade le contexte de tâche, pas la discipline.",
  SessionEnd: "SessionEnd non ponté en v1 (P91-D-14) : hors OCED-11 à OCED-19, non bloquant ; son absence dégrade l'archivage, pas la discipline.",
};

export class BridgeBuildError extends Error {
  constructor(msg) { super(`build-hooks-bridge : ${msg}`); this.name = "BridgeBuildError"; }
}

const FORBIDDEN = [
  [/\|/, "pipe `|`"], [/;/, "point-virgule"], [/&/, "esperluette"], [/[<>]/, "redirection"],
  [/\$/, "substitution ou variable `$`"], [/`/, "accent grave"], [/["']/, "guillemet"], [/[()]/, "parenthèse"], [/\\/, "antislash"],
];

export function splitCommand(hook) {
  if (!hook || typeof hook.command !== "string" || hook.command.trim() === "") throw new BridgeBuildError("commande absente");
  let bin;
  let args;
  let tolerant = false;
  if (Array.isArray(hook.args)) {
    bin = hook.command.trim();
    if (/\s/.test(bin)) throw new BridgeBuildError(`forme exec : le binaire « ${bin} » doit être un seul jeton`);
    args = hook.args.map(String);
  } else {
    let cmd = hook.command.trim();
    const m = /^(.*\S)\s+\|\|\s+true$/.exec(cmd);
    if (m) { cmd = m[1]; tolerant = true; }
    for (const [rx, label] of FORBIDDEN) {
      if (rx.test(cmd)) throw new BridgeBuildError(`commande non découpable (${label}) : ${hook.command}`);
    }
    const toks = cmd.split(/\s+/);
    bin = toks[0];
    args = toks.slice(1);
  }
  const probe = [bin, ...args].find((t) => t.includes("{{VF_SCRIPTS}}/") && t.endsWith(".sh"));
  if (!probe) throw new BridgeBuildError(`aucun script .sh sous {{VF_SCRIPTS}}/ dans : ${hook.command}`);
  const script = probe.slice(probe.lastIndexOf("/") + 1);
  if (!/^[A-Za-z0-9._-]+\.sh$/.test(script)) throw new BridgeBuildError(`nom de script invalide « ${script} »`);
  const timeoutMs = typeof hook.timeout === "number" ? hook.timeout * 1000 : null;
  return { script, bin, args, timeoutMs, tolerant };
}

export function buildTable({ modules, readHooks }) {
  const entries = [];
  for (const module of modules) {
    const data = readHooks(module);
    if (!data || !data.hooks) continue;
    for (const [event, groups] of Object.entries(data.hooks)) {
      let kind = KINDS[event];
      let reason;
      if (!kind) {
        if (!UNBRIDGED[event]) throw new BridgeBuildError(`événement « ${event} » non tranché (module ${module}) : à ponter ou à déclarer non ponté`);
        kind = "unbridged";
        reason = UNBRIDGED[event];
      }
      for (const group of groups) {
        for (const hook of group.hooks || []) {
          const s = splitCommand(hook);
          const e = {
            kind, event, matcher: group.matcher ?? null, module,
            script: s.script, bin: s.bin, args: s.args, timeoutMs: s.timeoutMs, tolerant: s.tolerant,
          };
          if (reason) e.reason = reason;
          entries.push(e);
        }
      }
    }
  }
  const counts = { pretool: 0, sessionstart: 0, stop: 0, unbridged: 0 };
  for (const e of entries) counts[e.kind]++;
  return { generator: GENERATOR, preset: PRESET, modules: [...modules], counts, entries };
}

export function serialize(table) {
  return JSON.stringify(table, null, 2) + "\n";
}

function parseArgs(argv) {
  const o = { check: false };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === "--check") o.check = true;
    else if (a === "--repo" || a === "--hooks-root" || a === "--table") o[a.slice(2).replace("-r", "R")] = argv[++i];
    else throw new BridgeBuildError(`option inconnue ${a}`);
  }
  return o;
}

function main(argv) {
  const here = path.dirname(fileURLToPath(import.meta.url));
  let o;
  try { o = parseArgs(argv); } catch (e) { console.error(e.message); return 2; }
  const repo = o.repo ? path.resolve(o.repo) : path.resolve(here, "../../..");
  const hooksRoot = o.hooksRoot ? path.resolve(o.hooksRoot) : path.join(repo, "plugin");
  const tableFile = o.table ? path.resolve(o.table) : path.join(here, "hooks-bridge.json");
  const r = spawnSync("bash", [path.join(repo, "plugin/_internal/resolve-preset.sh"), PRESET], { encoding: "utf8" });
  const modules = (r.stdout || "").split("\n").map((s) => s.trim()).filter(Boolean);
  if (r.status !== 0 || modules.length === 0) { console.error(`build-hooks-bridge : resolve-preset.sh ${PRESET} en échec (code ${r.status})`); return 2; }
  let text;
  try {
    const readHooks = (m) => {
      const f = path.join(hooksRoot, m, "hooks", "hooks.json");
      return existsSync(f) ? JSON.parse(readFileSync(f, "utf8")) : null;
    };
    text = serialize(buildTable({ modules, readHooks }));
  } catch (e) { console.error(e.message); return 2; }
  if (o.check) {
    const cur = existsSync(tableFile) ? readFileSync(tableFile, "utf8") : null;
    if (cur === text) return 0;
    console.log(`DERIVE ${tableFile}`);
    if (cur !== null) {
      try {
        const a = JSON.parse(cur).entries || [];
        const b = JSON.parse(text).entries;
        const i = b.findIndex((e, k) => JSON.stringify(e) !== JSON.stringify(a[k]));
        console.log(`première entrée divergente : ${i >= 0 ? i : b.length} ${i >= 0 ? JSON.stringify(b[i]) : ""}`);
      } catch { console.log("table committée illisible"); }
    } else console.log("table absente");
    return 1;
  }
  writeFileSync(tableFile, text);
  console.log(`table écrite : ${tableFile}`);
  return 0;
}

const self = (() => { try { return realpathSync(fileURLToPath(import.meta.url)); } catch { return ""; } })();
const entry = (() => { try { return process.argv[1] ? realpathSync(process.argv[1]) : ""; } catch { return ""; } })();
if (self && self === entry) process.exit(main(process.argv.slice(2)));
