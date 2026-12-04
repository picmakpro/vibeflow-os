// depth.test.mjs — S2 et S7 de la revue 90 : sous OpenCode, aucun texte généré n'ordonne de vérifier ou d'appeler un
// outil qui n'existe pas (`Agent`, `ToolSearch`, arrêt de tâche, `SendMessage`). Le contrôle de profondeur d'un
// coder porte sur l'outil `subagent` ; la fin de tour ne demande aucun arrêt de tâche.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { loadRules, compileRewriter } from '../generator/lib/rewrite.mjs';
import { readTree } from '../generator/lib/fsutil.mjs';
import { MODULE } from './agents-fixture.mjs';

const rw = compileRewriter(loadRules(JSON.parse(readFileSync(fileURLToPath(new URL('../generator/rules.json', import.meta.url)), 'utf8'))));
const one = (s) => rw.rewriteLine(s);
const DIST = readTree(`${MODULE}dist`);
const texts = () => [...DIST].filter(([p]) => !p.startsWith('scripts/') && p !== 'manifest.json').map(([p, f]) => [p, f.bytes.toString('utf8')]);
const lineHits = (re) => {
  const hits = [];
  for (const [p, t] of texts()) t.split('\n').forEach((l, i) => re.test(l) && hits.push(`${p}:${i + 1}`));
  return hits;
};

test('S2 : plus de sonde ToolSearch ni de select:Agent,Task dans dist/', () => {
  assert.deepEqual(lineHits(/select:Agent,Task/), []);
  assert.deepEqual(lineHits(/ToolSearch/), []);
});

test('S2 : le contrôle de profondeur porte sur l\'outil subagent, plus sur l\'outil Agent', () => {
  assert.deepEqual(lineHits(/outil `Agent` figure|outil Agent figure/), []);
  assert.deepEqual(lineHits(/outil `Agent`|outil Agent(?![A-Za-z])/), []);
  assert.deepEqual(lineHits(/`Agent` et `Task`/), []);
  assert.deepEqual(lineHits(/`Agent` est visible/), []);
  const coder = DIST.get('agents/vf-coder.md').bytes.toString('utf8');
  assert.match(coder, /l'outil `subagent` figure parmi tes outils de session/);
  assert.match(coder, /Absent ou refusé \(profondeur maximale `experimental\.subagent_depth` atteinte/);
});

test('S2 : règles de phrase de la profondeur (témoins unitaires)', () => {
  assert.equal(one("vérifie d'abord que l'outil `Agent` figure parmi tes outils de session."), "vérifie d'abord que l'outil `subagent` figure parmi tes outils de session.");
  assert.equal(one('Absent (constaté à la profondeur 3, `Task` compris — sonde `ToolSearch` `select:Agent,Task` :'), 'Absent ou refusé (profondeur maximale `experimental.subagent_depth` atteinte ; mesuré sous Claude Code :');
  assert.equal(one('profondeur 3, `Agent` et `Task` sont'), 'profondeur 3, `subagent` est');
  assert.equal(one('`Agent` est visible et un lancement'), '`subagent` est visible et un lancement');
  assert.equal(one('**absents**, quel que soit le type d\'agent'), '**refusé**, quel que soit le type d\'agent');
  assert.equal(one('(`ToolSearch` `select:Agent,Task` → « No matching'), '(mesuré sous Claude Code : « No matching');
  assert.equal(one('type d\'agent : `ToolSearch` `select:Agent,Task` rend « No matching'), 'type d\'agent : le lancement échoue — mesuré sous Claude Code : « No matching');
});

test('S7 : la fin de tour ne demande aucun arrêt de tâche', () => {
  assert.deepEqual(lineHits(/arrêt-de-tâche \(sans objet sous OpenCode\)[^.\n]*avant le rapport/), []);
  for (const a of ['vf-reviewer', 'vf-auditer', 'vf-crafter', 'vf-design-judge', 'vf-coder']) {
    const t = DIST.get(`agents/${a}.md`).bytes.toString('utf8');
    assert.match(t, /aucune tâche de fond vivante au rapport \(aucun arrêt de tâche sous OpenCode\), sinon `blocked`/, a);
  }
  assert.equal(one('commandes bornées, `TaskStop` avant le rapport, sinon `blocked`'), 'commandes bornées, aucune tâche de fond vivante au rapport (aucun arrêt de tâche sous OpenCode), sinon `blocked`');
});

test('S7 : aucune remontée n\'est écrite comme un appel fin-de-tour(main)', () => {
  assert.deepEqual(lineHits(/fin-de-tour\(/), []);
  assert.equal(one('relayé `SendMessage(main)` — x'), 'relayé `remontée à la session principale` — x');
  assert.equal(one('`SendMessage(to: "main")`, sinon'), '`remontée à la session principale`, sinon');
});

test('S7 : plus de « (outil Agent) » ni d\'outil `Task` en backticks', () => {
  assert.deepEqual(lineHits(/\(outil Agent\)/), []);
  assert.deepEqual(lineHits(/outil `Task`|outil \*\*`Task`\*\*/), []);
  assert.equal(one('(outil Agent)'), '(outil subagent)');
  assert.equal(one('l\'outil `Task`'), 'l\'outil `subagent`');
  assert.equal(one('l\'outil **`Task`**'), 'l\'outil **`subagent`**');
});
