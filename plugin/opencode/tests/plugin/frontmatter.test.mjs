import test from "node:test";
import assert from "node:assert/strict";
import { parseFrontmatter, FrontmatterError } from "../../lib/frontmatter.js";

const fm = (inner, body = "corps\n") => `---\n${inner}\n---\n${body}`;

test("scalaire simple, valeur avec « : » et guillemets typographiques rendue telle quelle", () => {
  const { data } = parseFrontmatter(fm('description: Lance l\'audit « complet » : densité, dette   \nname: x'));
  assert.equal(data.description, "Lance l'audit « complet » : densité, dette");
  assert.equal(data.name, "x");
});

test("double-quoté avec échappements", () => {
  const { data } = parseFrontmatter(fm('a: "x \\" y \\\\ z \\n t\\t é"'));
  assert.equal(data.a, 'x " y \\ z \n t\t é');
});

test("apostrophes avec '' ; booléens ; entiers", () => {
  const { data } = parseFrontmatter(fm("a: 'it''s'\nb: true\nc: false\nd: 200\ne: -3"));
  assert.deepEqual(data, { a: "it's", b: true, c: false, d: 200, e: -3 });
});

test("liste de scalaires", () => {
  const { data } = parseFrontmatter(fm("tools:\n  - a\n  - \"b c\"\n  - 'd'"));
  assert.deepEqual(data.tools, ["a", "b c", "d"]);
});

test("liste d'objets permissions", () => {
  const { data } = parseFrontmatter(fm('permissions:\n  - action: shell\n    resource: "*"\n    effect: allow\n  - action: read\n    resource: "*.env"\n    effect: ask'));
  assert.deepEqual(data.permissions, [
    { action: "shell", resource: "*", effect: "allow" },
    { action: "read", resource: "*.env", effect: "ask" },
  ]);
});

test("commentaires ignorés, CRLF toléré, corps = après le --- fermant", () => {
  const t = "---\r\n# c\r\nname: x\r\n---\r\nligne1\r\nligne2\r\n";
  const r = parseFrontmatter(t);
  assert.deepEqual(r.data, { name: "x" });
  assert.equal(r.body, "ligne1\nligne2\n");
});

test("texte sans frontmatter", () => {
  assert.deepEqual(parseFrontmatter("juste du texte\n"), { data: {}, body: "juste du texte\n" });
});

const refus = (label, inner, rx = /./) =>
  test(`refus nommé : ${label}`, () => {
    assert.throws(
      () => parseFrontmatter(fm(inner), { file: "f.md" }),
      (e) => e instanceof FrontmatterError && e.file === "f.md" && Number.isInteger(e.line) && e.message.includes("f.md") && e.message.includes(`ligne ${e.line}`) && rx.test(e.message),
    );
  });
refus("scalaire de bloc |", "a: x\nkey: |\n  texte", /bloc/);
refus("scalaire de bloc >", "key: >\n  texte", /bloc/);
refus("liste en ligne", "key: [a, b]", /ligne/);
refus("objet en ligne", "key: {a: 1}", /ligne/);
refus("ancre", "key: &x v", /ancre/);
refus("alias", "key: *x", /alias/);
refus("imbrication au-delà d'un objet de liste", "p:\n  - action: a\n    sub:\n      deep: 1", /imbriqu/);
refus("clé dupliquée", "a: 1\nb: 2\na: 3", /dupliqu/);
refus("clé dupliquée dans un objet de liste", "p:\n  - action: a\n    action: b", /dupliqu/);

test("refus nommé : délimiteur fermant absent", () => {
  assert.throws(() => parseFrontmatter("---\na: 1\nsuite", { file: "g.md" }), (e) => e instanceof FrontmatterError && e.line === 1 && e.file === "g.md");
});

test("le numéro de ligne désigne la ligne fautive du fichier", () => {
  assert.throws(() => parseFrontmatter(fm("a: 1\nb: 2\nc: |")), (e) => e.line === 4);
});
