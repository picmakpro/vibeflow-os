// Table outil OpenCode -> nom et entrée Claude (P91-D-08, formes mesurées M9) et payload PreToolUse de forme Claude.
// La décision (liste blanche, `cwd`, éclatement de `patch`) vit dans tool-policy.js (OC-D-24) ; `mapTool` n'en garde que la
// vue « un seul geste Claude » : null pour un outil sans geste unique (lecture seule, refusé, `patch` éclaté).
// Champs optionnels transmis s'ils sont présents : `offset`, `limit` (read), `replaceAll` -> `replace_all` (edit). Un `input`
// non objet ou un champ requis absent LÈVE (erreur interne -> refus).
import { ToolRefusal, planCall } from "./tool-policy.js";

export function mapTool(tool, input, cwd) {
  let plan;
  try {
    plan = planCall({ tool, input, projectDir: cwd, sessionDir: cwd });
  } catch (err) {
    if (err instanceof ToolRefusal) return null;
    throw err;
  }
  return plan.kind === "guard" && plan.calls.length === 1 ? plan.calls[0] : null;
}

export function buildPayload({ root, cwd, toolName, toolInput, agent }) {
  return { session_id: root, cwd, hook_event_name: "PreToolUse", tool_name: toolName, tool_input: toolInput, agent_type: agent };
}
