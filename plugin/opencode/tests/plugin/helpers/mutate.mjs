// Assistant de mutation (P91-D-15) : copie index.js, lib/, bridge/ et tests/plugin/ dans un dossier temporaire,
// applique UN remplacement exact, rejoue UN fichier de test et rend son code (non nul attendu pour un mutant tué).
// RÈGLE : le `node --test` enfant tourne SANS `NODE_TEST_CONTEXT`. Hérité d'un test parent, ce drapeau met l'enfant en
// mode « enfant d'un lanceur » : il rend 0 et n'écrit rien sur stdout même quand un test échoue (Node 24.21.0, mesuré à la
// planification : statut 0 et stdout vide hérité ; statut 1 et `# fail 1` une fois la variable retirée).
import { spawnSync } from "node:child_process";
import { cpSync, existsSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync, mkdirSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));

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

export function runMutant({ file, from, to, testFile, env = {} }) {
  if (to === from) throw new Error("mutant nul : `to` égale `from`");
  const root = pluginRoot();
  const tmp = mkdtempSync(path.join(tmpdir(), "vf-mut-"));
  const copy = path.join(tmp, "plugin", "opencode");
  try {
    mkdirSync(copy, { recursive: true });
    for (const rel of ["index.js", "lib", "bridge", "package.json"]) {
      const s = path.join(root, rel);
      if (existsSync(s)) cpSync(s, path.join(copy, rel), { recursive: true });
    }
    cpSync(path.join(root, "tests", "plugin"), path.join(copy, "tests", "plugin"), { recursive: true });
    symlinkSync(path.join(root, "dist"), path.join(copy, "dist"));
    const target = path.join(copy, file);
    const before = readFileSync(target, "utf8");
    const n = before.split(from).length - 1;
    if (n !== 1) throw new Error(`mutant refusé : « ${from.slice(0, 60)} » apparaît ${n} fois dans ${file} (exactement 1 attendu)`);
    const after = before.replace(from, () => to);
    if (after === before) throw new Error("mutant nul : aucun octet changé");
    writeFileSync(target, after);
    const r = spawnSync(process.execPath, ["--test", "--test-reporter=tap", path.join(copy, "tests", "plugin", testFile)], {
      env: childTestEnv({ VF_TEST_REPO_ROOT: repoRoot(), ...env }),
      encoding: "utf8",
      timeout: 120000,
      cwd: tmp,
    });
    return { code: r.status === null ? 124 : r.status, stdout: r.stdout || "", stderr: r.stderr || "" };
  } finally {
    rmSync(tmp, { recursive: true, force: true });
  }
}
