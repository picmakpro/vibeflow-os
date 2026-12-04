// Assistant de mutation (P91-D-15, OC-D-24 g) : copie index.js, lib/, bridge/, tests/plugin/ et l'enveloppeur bash dans un
// dossier temporaire, applique UN remplacement exact, rejoue UN fichier de test et rend son verdict.
//
// RÈGLE 1 : le `node --test` enfant tourne SANS `NODE_TEST_CONTEXT`. Hérité d'un test parent, ce drapeau met l'enfant en
// mode « enfant d'un lanceur » : il rend 0 et n'écrit rien sur stdout même quand un test échoue (Node 24.21.0).
//
// RÈGLE 2 (incident du 2026-12-04 : processus `node --test` orphelins sous `vf-mut-*`, charge machine 330, `--test-timeout=0`) :
//  (1) délai par mutant : `--test-timeout` NON nul côté enfant + délai dur côté harnais (`timeoutMs`) ;
//  (2) l'enfant est lancé en GROUPE de processus (`detached`) et tué en entier (`process.kill(-pid)`, SIGTERM puis SIGKILL),
//      puis balayé par chemin (`pgrep -f <dossier temporaire>`) pour les descendants qui auraient quitté le groupe ;
//  (3) le dossier temporaire est retiré en `finally` ET à la sortie du processus parent (exit, SIGINT, SIGTERM, SIGHUP) ;
//  (4) un mutant qui fait pendre la suite est compté TUÉ PAR DÉLAI (`killedBy: "timeout"`, code 124), jamais relancé, et se
//      distingue d'un tué par assertion (`killedBy: "assertion"`) ; un mutant qui survit : `killedBy: "survived"` ;
//  (5) concurrence plafonnée à 2 mutants simultanés, TOUS processus confondus (sémaphore de dossiers dans le dossier temporaire).
import { spawn, spawnSync } from "node:child_process";
import { cpSync, existsSync, mkdtempSync, mkdirSync, readFileSync, rmSync, statSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));

export const MAX_CONCURRENCY = 2;
export const stats = { live: 0, peak: 0 }; // mutants en cours dans CE processus (preuve du plafond)
export const DEFAULT_MUTANT_TIMEOUT_MS = 90000;
const SLOT_WAIT_MS = 30 * 60 * 1000;
const KILL_GRACE_MS = 2000;
const MAX_OUT = 1024 * 1024;

export function pluginRoot() {
  return path.resolve(here, "../../..");
}

export function repoRoot() {
  return process.env.VF_TEST_REPO_ROOT || path.resolve(here, "../../../../..");
}

export function childTestEnv(extra = {}) {
  const env = { ...process.env, ...extra };
  delete env.NODE_TEST_CONTEXT;
  return env;
}

// ---- état de nettoyage du processus parent ----------------------------------------------------------------------------
const liveGroups = new Set(); // pid de chef de groupe des enfants vivants
const liveDirs = new Set(); // dossiers temporaires de mutant
const heldSlots = new Set(); // dossiers de sémaphore tenus par CE processus
let hooked = false;

const killGroup = (pid, sig) => {
  try { process.kill(-pid, sig); } catch { /* groupe déjà vide */ }
};

function sweepByPath(dir) {
  // descendants sortis du groupe (`detached` d'un script du mutant) : tout processus dont la ligne de commande cite le dossier
  const r = spawnSync("pgrep", ["-f", dir.replace(/[^A-Za-z0-9_/-]/g, "\\$&")], { encoding: "utf8" });
  for (const line of String(r.stdout || "").split("\n")) {
    const pid = Number(line.trim());
    if (Number.isInteger(pid) && pid > 1 && pid !== process.pid) {
      try { process.kill(pid, "SIGKILL"); } catch { /* déjà mort */ }
    }
  }
}

function cleanupAll() {
  for (const pid of liveGroups) killGroup(pid, "SIGKILL");
  for (const d of liveDirs) { sweepByPath(d); rmSync(d, { recursive: true, force: true }); }
  for (const s of heldSlots) rmSync(s, { recursive: true, force: true });
  liveGroups.clear(); liveDirs.clear(); heldSlots.clear();
}

function hookExit() {
  if (hooked) return;
  hooked = true;
  process.on("exit", cleanupAll);
  const sigs = { SIGINT: 130, SIGTERM: 143, SIGHUP: 129 };
  for (const [sig, code] of Object.entries(sigs)) process.once(sig, () => { cleanupAll(); process.exit(code); });
}

// ---- sémaphore inter-processus (≤ 2) ----------------------------------------------------------------------------------
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const slotName = (i) => path.join(tmpdir(), `vfmutsem-${i}`);

function slotIsStale(dir) {
  let pid = NaN;
  try { pid = Number(readFileSync(path.join(dir, "pid"), "utf8").trim()); } catch { /* pas encore écrit */ }
  if (Number.isInteger(pid) && pid > 0) {
    try { process.kill(pid, 0); return false; } catch (e) { return e.code === "ESRCH"; }
  }
  try { return Date.now() - statSync(dir).mtimeMs > 10000; } catch { return false; }
}

async function acquireSlot(limit) {
  const deadline = Date.now() + SLOT_WAIT_MS;
  for (;;) {
    for (let i = 0; i < limit; i++) {
      const dir = slotName(i);
      try {
        mkdirSync(dir);
        writeFileSync(path.join(dir, "pid"), String(process.pid));
        heldSlots.add(dir);
        return dir;
      } catch (e) {
        if (e.code !== "EEXIST") throw e;
        if (slotIsStale(dir)) rmSync(dir, { recursive: true, force: true });
      }
    }
    if (Date.now() > deadline) throw new Error("mutant : aucun créneau de concurrence libre (délai de 30 min dépassé)");
    await sleep(250);
  }
}

const releaseSlot = (dir) => { heldSlots.delete(dir); rmSync(dir, { recursive: true, force: true }); };

// ---- exécution d'un mutant --------------------------------------------------------------------------------------------
function runGrouped({ args, env, cwd, timeoutMs }) {
  return new Promise((resolve) => {
    let out = "";
    let err = "";
    let timedOut = false;
    let settled = false;
    const child = spawn(process.execPath, args, { env, cwd, detached: true, stdio: ["ignore", "pipe", "pipe"] });
    liveGroups.add(child.pid);
    const done = (code, signal) => {
      if (settled) return;
      settled = true;
      clearTimeout(timer); clearTimeout(forceTimer);
      killGroup(child.pid, "SIGKILL"); // plus aucun descendant, même si l'enfant est sorti proprement
      liveGroups.delete(child.pid);
      resolve({ code: timedOut ? 124 : code === null ? (signal ? 128 : 1) : code, signal, stdout: out, stderr: err, timedOut });
    };
    const take = (which) => (c) => {
      const s = c.toString("utf8");
      if (which === "out" && out.length < MAX_OUT) out += s;
      else if (which === "err" && err.length < MAX_OUT) err += s;
    };
    child.stdout.on("data", take("out"));
    child.stderr.on("data", take("err"));
    child.stdout.on("error", () => {});
    child.stderr.on("error", () => {});
    child.on("error", () => done(1, null));
    child.on("close", (code, signal) => done(code, signal));
    let forceTimer = null;
    const timer = setTimeout(() => {
      timedOut = true;
      killGroup(child.pid, "SIGTERM");
      forceTimer = setTimeout(() => { killGroup(child.pid, "SIGKILL"); done(null, "SIGKILL"); }, KILL_GRACE_MS);
    }, timeoutMs);
  });
}

export async function runMutant({ file, from, to, testFile, env = {}, timeoutMs } = {}) {
  if (to === from) throw new Error("mutant nul : `to` égale `from`");
  const root = pluginRoot();
  // validation AVANT toute ressource (créneau, dossier) : un mutant mal formé ne laisse rien derrière lui
  const original = readFileSync(path.join(root, file), "utf8");
  const n = original.split(from).length - 1;
  if (n !== 1) throw new Error(`mutant refusé : « ${from.slice(0, 60)} » apparaît ${n} fois dans ${file} (exactement 1 attendu)`);
  const after = original.replace(from, () => to);
  if (after === original) throw new Error("mutant nul : aucun octet changé");

  const limit = Math.max(1, Math.min(MAX_CONCURRENCY, Number(process.env.VF_MUT_CONCURRENCY) || MAX_CONCURRENCY));
  const hardMs = Number(timeoutMs) > 0 ? Number(timeoutMs) : Number(process.env.VF_MUT_TIMEOUT_MS) > 0 ? Number(process.env.VF_MUT_TIMEOUT_MS) : DEFAULT_MUTANT_TIMEOUT_MS;
  const testMs = Math.max(1000, hardMs - 10000); // jamais 0 : `--test-timeout=0` = pas de délai

  hookExit();
  const slot = await acquireSlot(limit);
  const t0 = Date.now(); // après l'attente d'un créneau : la durée mesurée est celle du mutant seul
  stats.live += 1;
  stats.peak = Math.max(stats.peak, stats.live);
  let tmp = null;
  try {
    tmp = mkdtempSync(path.join(tmpdir(), "vf-mut-"));
    liveDirs.add(tmp);
    const copy = path.join(tmp, "plugin", "opencode");
    mkdirSync(path.join(copy, "tests"), { recursive: true });
    for (const rel of ["index.js", "lib", "bridge", "package.json"]) {
      const s = path.join(root, rel);
      if (existsSync(s)) cpSync(s, path.join(copy, rel), { recursive: true });
    }
    cpSync(path.join(root, "tests", "plugin"), path.join(copy, "tests", "plugin"), { recursive: true });
    const wrapper = path.join(root, "tests", "test-plugin-v2.sh"); // enveloppeur : enveloppeur.test.mjs le rejoue
    if (existsSync(wrapper)) cpSync(wrapper, path.join(copy, "tests", "test-plugin-v2.sh"));
    symlinkSync(path.join(root, "dist"), path.join(copy, "dist"));
    writeFileSync(path.join(copy, file), after);
    const r = await runGrouped({
      args: ["--test", "--test-reporter=tap", `--test-timeout=${testMs}`, path.join(copy, "tests", "plugin", testFile)],
      env: childTestEnv({ VF_TEST_REPO_ROOT: repoRoot(), ...env }),
      cwd: tmp,
      timeoutMs: hardMs,
    });
    const timedOutByTest = /test timed out after|testTimeoutFailure/.test(`${r.stdout}\n${r.stderr}`);
    const killedBy = r.timedOut || timedOutByTest ? "timeout" : r.code !== 0 ? "assertion" : "survived";
    return { code: r.code, killedBy, stdout: r.stdout, stderr: r.stderr, tmp, ms: Date.now() - t0 };
  } finally {
    if (tmp) {
      sweepByPath(tmp);
      rmSync(tmp, { recursive: true, force: true });
      liveDirs.delete(tmp);
    }
    stats.live -= 1;
    releaseSlot(slot);
  }
}

// Verdict d'un test de mutation : tué (code non nul) ; le motif du coup (délai ou assertion) est inscrit dans la sortie.
export function reportKill(t, name, r, assert) {
  const how = r.killedBy === "timeout" ? "délai" : "assertion";
  if (r.killedBy !== "survived") t?.diagnostic?.(`mutant « ${name} » tué par ${how}`);
  assert.notEqual(r.code, 0, `mutant « ${name} » SURVIT\n${r.stdout.slice(-400)}`);
}
