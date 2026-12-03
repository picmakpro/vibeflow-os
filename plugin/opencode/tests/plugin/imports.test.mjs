// P91-D-02 : aucune dépendance d'exécution — lit les sources au moment où il tourne.
import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync, readdirSync, existsSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");

export function specifiers(src) {
  const out = [];
  const rx = [
    /\bimport\s+(?:[^"'`;]*?\s+from\s+)?["']([^"']+)["']/g,
    /\bexport\s+[^"'`;]*?\s+from\s+["']([^"']+)["']/g,
    /\bimport\s*\(\s*["']([^"']+)["']\s*\)/g,
  ];
  for (const r of rx) for (const m of src.matchAll(r)) out.push(m[1]);
  return out;
}

function sources() {
  const files = [];
  if (existsSync(path.join(root, "index.js"))) files.push(path.join(root, "index.js"));
  const lib = path.join(root, "lib");
  if (existsSync(lib)) for (const f of readdirSync(lib)) if (f.endsWith(".js")) files.push(path.join(lib, f));
  return files;
}

test("index.js et lib/*.js n'importent que ./, ../ ou node:", () => {
  const files = sources();
  assert.ok(files.length > 0, "aucun fichier lu (vert à vide interdit)");
  for (const f of files) {
    for (const s of specifiers(readFileSync(f, "utf8"))) {
      assert.ok(s.startsWith("./") || s.startsWith("../") || s.startsWith("node:"), `${path.relative(root, f)} : import interdit « ${s} »`);
    }
  }
});

test("l'extracteur voit les trois formes d'import", () => {
  const s = specifiers('import a from "x";\nexport { b } from "y";\nconst c = await import("z");\nimport "w";');
  assert.deepEqual(s.sort(), ["w", "x", "y", "z"]);
});
