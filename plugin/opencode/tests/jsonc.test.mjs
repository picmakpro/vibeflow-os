// jsonc.test.mjs — analyseur et éditeur préservant de tools/lib/jsonc.mjs (92-05, cas J1 à J10).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { parseJsonc, JsoncError, JsoncPathError, getAt, setAt, unsetAt, detectIndent } from '../tools/lib/jsonc.mjs';

const same = (a, b) => assert.deepEqual(a, b);

test('J1 : commentaires, virgules finales, échappements et littéraux = JSON.parse du texte nettoyé', () => {
  const src = `{
  // ligne
  "a": 1, /* bloc */
  "b": [1, /* dans un tableau */ 2, 3,],
  "c" /* entre clé et deux-points */ : /* avant valeur */ "x\\"y\\\\z\\u00e9",
  "d": { "e": true, "f": false, "g": null, "h": -1.5e2, },
}`;
  const clean = '{"a":1,"b":[1,2,3],"c":"x\\"y\\\\z\\u00e9","d":{"e":true,"f":false,"g":null,"h":-1.5e2}}';
  same(parseJsonc(src).value, JSON.parse(clean));
});

test('J1 : un tableau et des scalaires à la racine', () => {
  same(parseJsonc('[1, "a", null,] // fin').value, [1, 'a', null]);
  same(parseJsonc('  42 ').value, 42);
});

test('J1 : le BOM est toléré', () => {
  same(parseJsonc('﻿{"a":1}').value, { a: 1 });
});

test('J2 : accolade non fermée, ligne et colonne', () => {
  assert.throws(() => parseJsonc('{\n  "a": 1\n'), (e) => e instanceof JsoncError && e.line === 3 && Number.isInteger(e.column));
});

test('J2 : chaîne non terminée, deux valeurs, clé non chaîne, virgule double, commentaire ouvert', () => {
  assert.throws(() => parseJsonc('{"a": "x\n}'), JsoncError);
  assert.throws(() => parseJsonc('{"a":1} {"b":2}'), JsoncError);
  assert.throws(() => parseJsonc('{a: 1}'), JsoncError);
  assert.throws(() => parseJsonc('{"a":1,,}'), JsoncError);
  assert.throws(() => parseJsonc('{"a":1} /* ouvert'), JsoncError);
  assert.throws(() => parseJsonc(''), JsoncError);
  assert.throws(() => parseJsonc('[1 2]'), JsoncError);
});

test('J3 : setAt remplace la seule valeur, commentaire de fin de ligne intact', () => {
  const src = '{\n  "agents": {\n    "vf-coder": { "model": "old/x" }, // garde-moi\n    "z": 1\n  }\n}\n';
  const out = setAt(src, ['agents', 'vf-coder', 'model'], 'venice/z-ai-glm-5-3');
  assert.equal(out, src.replace('"old/x"', '"venice/z-ai-glm-5-3"'));
});

test('J4 : insertion après le dernier membre, virgule posée avant le commentaire de fin de ligne', () => {
  const src = '{\n  "a": 1,\n  "b": 2 // note de b\n}\n';
  const out = setAt(src, ['c'], 'x');
  assert.equal(out, '{\n  "a": 1,\n  "b": 2, // note de b\n  "c": "x"\n}\n');
  same(parseJsonc(out).value, { a: 1, b: 2, c: 'x' });
});

test('J4 : indentation détectée sur les membres voisins (tabulations)', () => {
  const out = setAt('{\n\t"a": 1\n}\n', ['b'], 2);
  assert.equal(out, '{\n\t"a": 1,\n\t"b": 2\n}\n');
});

test('J5 : un fichier à virgules finales garde ce style', () => {
  const src = '{\n  "a": 1,\n  "b": 2, // fin\n}\n';
  const out = setAt(src, ['c'], 3);
  assert.equal(out, '{\n  "a": 1,\n  "b": 2, // fin\n  "c": 3,\n}\n');
});

test('J6 : objet vide {} et { } ouverts sur plusieurs lignes', () => {
  assert.equal(setAt('{\n  "agents": {}\n}\n', ['agents', 'x'], 1), '{\n  "agents": {\n    "x": 1\n  }\n}\n');
  assert.equal(setAt('{\n  "agents": { }\n}\n', ['agents', 'x'], 1), '{\n  "agents": {\n    "x": 1\n  }\n}\n');
  assert.equal(setAt('{}', ['a'], 1), '{\n  "a": 1\n}');
});

test('J7 : chemin à objets intermédiaires manquants, clé avec / et . traitée comme une clé', () => {
  const src = '{\n  "providers": {}\n}\n';
  const out = setAt(src, ['providers', 'openrouter', 'models', 'z-ai/glm-5.3', 'body', 'provider'], { order: ['z-ai'] });
  const v = parseJsonc(out).value;
  same(v.providers.openrouter.models['z-ai/glm-5.3'].body.provider, { order: ['z-ai'] });
  assert.equal(Object.keys(v.providers.openrouter.models).length, 1);
  assert.ok(out.includes('"z-ai/glm-5.3": {'));
});

test('J7 : insertion dans un objet sur une seule ligne', () => {
  const out = setAt('{ "a": 1 }', ['b'], 2);
  same(parseJsonc(out).value, { a: 1, b: 2 });
});

test('J8 : unsetAt retire le membre et sa virgule, voisins et commentaires intacts', () => {
  const src = '{\n  // tête\n  "a": 1, // a\n  "b": 2, /* b */\n  "c": 3 // c\n}\n';
  assert.equal(unsetAt(src, ['b']), '{\n  // tête\n  "a": 1, // a\n  "c": 3 // c\n}\n');
  assert.equal(unsetAt(src, ['c']), '{\n  // tête\n  "a": 1, // a\n  "b": 2 /* b */\n}\n');
});

test('J8 : setAt puis unsetAt d\'un membre absent rend le texte d\'origine', () => {
  for (const src of ['{\n  "a": 1, // x\n  "b": 2 // y\n}\n', '{\n  "a": 1,\n  "b": 2,\n}\n', '{\n  "a": {\n    "k": 1\n  }\n}\n']) {
    const set = setAt(src, ['a2', 'deep'], { v: [1] });
    assert.notEqual(set, src);
    assert.equal(unsetAt(set, ['a2']), src);
  }
});

test('J8 : unsetAt d\'un chemin absent ne change rien', () => {
  const src = '{"a":1}';
  assert.equal(unsetAt(src, ['x']), src);
  assert.equal(unsetAt(src, ['a', 'b']), src);
});

test('J9 : un chemin qui traverse un non-objet lève une erreur nommée, texte inchangé', () => {
  const src = '{"agents": "x"}';
  assert.throws(() => setAt(src, ['agents', 'vf-coder', 'model'], 'm'), (e) => e instanceof JsoncPathError && /agents/.test(e.message));
  assert.throws(() => setAt('[1]', ['a'], 1), JsoncPathError);
  assert.throws(() => setAt(src, [], 1), JsoncPathError);
});

test('J10 : getAt rend la valeur ou undefined', () => {
  const src = '{"a": {"b": [1, 2]}} // c';
  same(getAt(src, ['a', 'b']), [1, 2]);
  assert.equal(getAt(src, ['a', 'z']), undefined);
  assert.equal(getAt(src, ['a', 'b', 'c', 'd']), undefined);
});

test('J10 : CRLF préservé et insertions en CRLF', () => {
  const src = '{\r\n  "a": 1, // x\r\n  "b": 2\r\n}\r\n';
  const out = setAt(src, ['c'], 3);
  assert.equal(out, '{\r\n  "a": 1, // x\r\n  "b": 2,\r\n  "c": 3\r\n}\r\n');
  assert.equal(out.replace(/\r\n/g, '').includes('\n'), false);
  assert.equal(unsetAt(out, ['c']), src);
});

test('detectIndent : première ligne indentée, 2 espaces par défaut', () => {
  assert.equal(detectIndent('{\n    "a": 1\n}'), '    ');
  assert.equal(detectIndent('{}'), '  ');
});

test('valeur insérée imbriquée ré-indentée au niveau voulu', () => {
  const out = setAt('{\n  "a": {\n    "b": 1\n  }\n}\n', ['a', 'c'], { x: { y: 1 } });
  assert.equal(out, '{\n  "a": {\n    "b": 1,\n    "c": {\n      "x": {\n        "y": 1\n      }\n    }\n  }\n}\n');
});
