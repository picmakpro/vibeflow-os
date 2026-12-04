// agents-fixture.mjs — aide de test partagée (ne se termine pas par .test.mjs : non découverte comme suite) :
// produit en mémoire les 9 textes d'agents générés (8 sous-agents + primaire) depuis les vraies sources.
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { loadSnapshot } from '../generator/lib/fsutil.mjs';
import { loadRules, compileRewriter } from '../generator/lib/rewrite.mjs';
import { planAgents, convertSubagent, composePrimary } from '../generator/lib/agents.mjs';

export const MODULE = fileURLToPath(new URL('../', import.meta.url));
export const PLUGIN = fileURLToPath(new URL('../../', import.meta.url));
const read = (p) => readFileSync(p, 'utf8');
export const perimeter = JSON.parse(read(`${MODULE}generator/perimeter.json`));
export const topology = JSON.parse(read(`${MODULE}generator/topology.json`));
export const loaded = loadRules(JSON.parse(read(`${MODULE}generator/rules.json`)));
export const rewriter = compileRewriter(loaded);
export const templates = {
  notice: read(`${MODULE}generator/templates/notice.md`),
  endContract: read(`${MODULE}generator/templates/end-contract.md`),
  endContractBase: read(`${MODULE}generator/templates/end-contract-base.md`),
  primary: read(`${MODULE}generator/templates/vibeflow.md`),
};
export const snapshot = loadSnapshot(PLUGIN, perimeter);
export const plan = planAgents(snapshot, perimeter, topology);

// Map<id, texte généré> des 9 agents
export function buildAllAgentTexts() {
  const out = new Map();
  for (const g of plan.generated) {
    out.set(
      g.id,
      convertSubagent({
        id: g.id,
        sourceRel: g.source,
        sourceText: snapshot.get(g.source).bytes.toString('utf8'),
        topology,
        perimeter,
        rewriter,
        noticeTriggers: loaded.noticeTriggers,
        templates,
      }).text,
    );
  }
  out.set('vibeflow', composePrimary({ topology, template: templates.primary, perimeter }).text);
  return out;
}
