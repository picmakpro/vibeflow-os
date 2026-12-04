// native.mjs — étape `native` (92-07, P92-D-08, OC-D-23 a) : les fichiers écrits à la main sous native/ (commandes
// /vf-init, /vf-models, /vf-model-probe) sont copiés tels quels dans dist/, au même chemin relatif. dist/ reste ainsi
// la seule source des commandes enregistrées par le plugin (Phase 91) et le gate de dérive les compare comme tout
// le reste. Fonctions pures hors `readNative` (lecture de disque par fsutil seulement).

import { join } from 'node:path';
import { readTree, pathExists, cmpCodeUnits } from './fsutil.mjs';

// Map<rel, {bytes, executable}> de <moduleRoot>/native ; un dossier absent rend une Map vide.
export function readNative(moduleRoot) {
  const dir = join(moduleRoot, 'native');
  return pathExists(dir) ? readTree(dir) : new Map();
}

// natives : Map<rel, {bytes, executable}> ; generated : Set des chemins de sortie déjà produits.
// Rend Map<distRel, {bytes, executable}> triée par code units ; lève une erreur qui nomme le chemin en cas de collision.
export function collectNative(natives, generated) {
  const out = new Map();
  for (const rel of [...natives.keys()].sort(cmpCodeUnits)) {
    if (generated.has(rel)) throw new Error(`native: collision, une sortie générée occupe déjà ${rel}`);
    const f = natives.get(rel);
    out.set(rel, { bytes: Buffer.from(f.bytes), executable: f.executable });
  }
  return out;
}
