// frontmatter.test.mjs — lecture brute du frontmatter (P90-D-05), sur des sources réelles et des cas rouges.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { splitFrontmatter, rawDescriptionLine, fieldValue } from '../generator/lib/frontmatter.mjs';

const PLUGIN = fileURLToPath(new URL('../../', import.meta.url));
const read = (rel) => readFileSync(PLUGIN + rel, 'utf8');

test('description de vf-reviewer : ligne brute, guillemets compris, octet pour octet', () => {
  const text = read('dev-orchestrator/agents/vf-reviewer.md');
  const p = splitFrontmatter(text);
  const line3 = text.split('\n')[2];
  assert.ok(p.fields.description.raw.startsWith('description: "'));
  assert.equal(p.fields.description.raw, line3);
  assert.equal(rawDescriptionLine(p, 'vf-reviewer'), line3);
  const closing = text.split('\n').indexOf('---', 1);
  assert.equal(p.bodyStartLine, closing + 2);
  assert.equal(text.split('\n')[p.bodyStartLine - 1], p.body.split('\n')[0]);
});

test('liste skills: de skill-creator, commentaires # ignorés', () => {
  const p = splitFrontmatter(read('skill-creator/AGENT.md'));
  assert.deepEqual(fieldValue(p, 'skills'), ['skill-creator', 'skill-creator-workflow']);
});

test('clé absente : fieldValue rend null', () => {
  const p = splitFrontmatter('---\nname: x\ndescription: "a"\n---\ncorps\n');
  assert.equal(fieldValue(p, 'memory'), null);
  assert.equal(fieldValue(p, 'name'), 'x');
});

test('rouge : description en scalaire bloc', () => {
  const p = splitFrontmatter('---\nname: x\ndescription: >\n  une\n  autre\n---\nc\n');
  assert.throws(() => rawDescriptionLine(p, 'bloc'), /description.*une seule ligne/);
});

test('rouge : description suivie d\'une ligne indentée de continuation', () => {
  const p = splitFrontmatter('---\nname: x\ndescription: debut\n  suite\n---\nc\n');
  assert.throws(() => rawDescriptionLine(p, 'cont'), /description.*une seule ligne/);
});

test('rouge : description absente', () => {
  const p = splitFrontmatter('---\nname: x\n---\nc\n');
  assert.throws(() => rawDescriptionLine(p, 'absente'), /description.*une seule ligne/);
});

test('témoin vert : description sur une ligne, non guillemetée, avec « : » interne', () => {
  const p = splitFrontmatter('---\nname: x\ndescription: Utiliser quand : cas A\n---\nc\n');
  assert.equal(rawDescriptionLine(p, 'v'), 'description: Utiliser quand : cas A');
});

test('rouge : frontmatter non fermé / absent', () => {
  assert.throws(() => splitFrontmatter('---\nname: x\ncorps\n'), /frontmatter: frontmatter non fermé/);
  assert.throws(() => splitFrontmatter('name: x\n'), /frontmatter: frontmatter absent/);
});

test('le décompte de lignes du corps reste exact (aucun retrait de lignes vides)', () => {
  const text = '---\nname: x\n---\n\n\nA\n\n';
  const p = splitFrontmatter(text);
  assert.equal(p.body, '\n\nA\n\n');
  assert.equal(p.fmLines.length + 2 + p.body.split('\n').length, text.split('\n').length);
});

test('sources réelles : tous les agents du périmètre ont une description sur une ligne', () => {
  const files = [
    'conductor/AGENT.md',
    'validator/AGENT.md',
    'skill-creator/AGENT.md',
    'dev-orchestrator/AGENT.md',
    'design-orchestrator/AGENT.md',
    'dev-orchestrator/agents/vf-auditer.md',
    'dev-orchestrator/agents/vf-coder.md',
    'dev-orchestrator/agents/vf-dev-manager.md',
    'dev-orchestrator/agents/vf-reviewer.md',
    'design-orchestrator/agents/vf-crafter.md',
    'design-orchestrator/agents/vf-design-judge.md',
    'design-orchestrator/agents/vf-design-manager.md',
  ];
  for (const f of files) {
    const p = splitFrontmatter(read(f));
    assert.match(rawDescriptionLine(p, f), /^description: /);
  }
});
