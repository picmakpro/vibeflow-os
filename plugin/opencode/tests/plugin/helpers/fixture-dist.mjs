// Fixture `dist/` fabriquée dans un mkdtemp (aucun .md à frontmatter committé sous plugin/).
import { mkdtempSync, mkdirSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { makePaths } from "../../../lib/paths.js";

const perms = (...rules) => rules.map(([a, r, e]) => `  - action: "${a}"\n    resource: "${r}"\n    effect: ${e}`).join("\n");

export function makeFixtureDist() {
  const root = mkdtempSync(path.join(tmpdir(), "vf-dist-"));
  const paths = makePaths(root);
  for (const d of [paths.agentsDir, paths.skillsDir, paths.commandsDir, paths.scriptsDir]) mkdirSync(d, { recursive: true });
  const w = (p, t) => { mkdirSync(path.dirname(p), { recursive: true }); writeFileSync(p, t); };

  w(path.join(paths.agentsDir, "vibeflow.md"),
    `---\ndescription: Primaire\nmode: primary\nsteps: 40\npermissions:\n${perms(["*", "*", "deny"], ["read", "*", "allow"], ["subagent", "vf-coder", "allow"])}\n---\nCorps du primaire\n`);
  w(path.join(paths.agentsDir, "vf-coder.md"),
    `---\ndescription: "Pilote : « cycle » de dev"\nmode: subagent\nhidden: true\nsteps: 120\npermissions:\n${perms(["edit", "*", "allow"], ["shell", "*", "allow"])}\n---\nCorps du codeur\n`);
  w(path.join(paths.agentsDir, "vf-reviewer.md"),
    `---\ndescription: Revue\nmode: subagent\nhidden: true\nmodel: x\nsteps: 60\npermissions:\n${perms(["read", "*", "allow"])}\n---\nCorps du relecteur\n`);
  w(path.join(paths.agentsDir, "casse.md"), "---\ndescription: |\n  bloc\n---\ncorps\n");
  w(path.join(paths.agentsDir, "README.txt"), "parasite\n");
  w(path.join(paths.agentsDir, "sub", "profond.md"), "---\ndescription: x\n---\n");

  w(path.join(paths.skillsDir, "vf-planning", "SKILL.md"), "---\nname: vf-planning\ndescription: Planning du lab\n---\nCorps planning\n");
  w(path.join(paths.skillsDir, "vf-debug", "SKILL.md"), "---\nname: vf-debug\ndescription: Debug\n---\nCorps debug\n");
  w(path.join(paths.skillsDir, "notes.txt"), "parasite\n");
  mkdirSync(path.join(paths.skillsDir, "vide"), { recursive: true });

  w(path.join(paths.commandsDir, "vf-plan.md"), "---\ndescription: Planifie\nagent: vibeflow\n---\nPlan : $ARGUMENTS puis encore $ARGUMENTS\n");
  w(path.join(paths.commandsDir, "vf-progress.md"), "---\ndescription: Avancement\n---\nOù en est-on ? $ARGUMENTS\n");
  w(path.join(paths.commandsDir, "README.txt"), "parasite\n");
  return { root, paths };
}
