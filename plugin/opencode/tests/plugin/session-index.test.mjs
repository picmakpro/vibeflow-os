import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { existsSync, lstatSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, realpathSync, statSync, symlinkSync, utimesSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { SESSION_ID_RE, SessionIndexError, createSessionIndex, resolveIndexDir } from "../../lib/session-index.js";

const git = (cwd, ...a) => spawnSync("git", ["-c", "user.name=t", "-c", "user.email=t@vf.invalid", "-c", "commit.gpgsign=false", ...a], { cwd, encoding: "utf8" });
const tmp = (p = "vf-si-") => realpathSync(mkdtempSync(path.join(tmpdir(), p)));

test("dossier d'index dans un dépôt git, partagé avec un worktree lié", () => {
  const repo = tmp();
  git(repo, "init", "-q");
  git(repo, "commit", "-q", "--allow-empty", "-m", "x");
  const wt = path.join(tmp(), "wt");
  assert.equal(git(repo, "worktree", "add", "-q", wt, "-b", "b").status, 0);
  const a = resolveIndexDir(repo);
  const b = resolveIndexDir(wt);
  assert.equal(a, path.join(realpathSync(path.join(repo, ".git")), "vf-opencode", "sessions"));
  assert.equal(b, a);
  if (process.platform !== "win32") assert.equal(statSync(a).mode & 0o777, 0o700);
});

test("hors dépôt git : <projet>/.opencode/vf-sessions", () => {
  const d = tmp();
  assert.equal(resolveIndexDir(d), path.join(d, ".opencode", "vf-sessions"));
  assert.ok(existsSync(path.join(d, ".opencode", "vf-sessions")));
});

function freshIndex() {
  const base = tmp();
  const dir = path.join(base, "idx");
  mkdirSync(dir);
  return { base, dir, idx: createSessionIndex(dir) };
}

test("write rejette les identifiants hostiles sans créer de fichier", () => {
  const { base, dir, idx } = freshIndex();
  for (const bad of ["../x", "a/b", "a b", "", "."]) assert.throws(() => idx.write(bad, "R"), SessionIndexError, bad);
  assert.throws(() => idx.write("C1", "r,1"), SessionIndexError);
  assert.deepEqual(readdirSync(dir), []);
  assert.equal(existsSync(path.join(base, "x")), false);
});

test("contenu écrit = racine + saut de ligne ; même classe de caractères que bash", () => {
  const { dir, idx } = freshIndex();
  assert.equal(idx.write("C1", "R"), true);
  assert.equal(readFileSync(path.join(dir, "C1"), "utf8"), "R\n");
  assert.equal(SESSION_ID_RE.source, "^[A-Za-z0-9_-]+$");
  assert.equal(idx.write("C1", "R"), false);
});

test("un lien symbolique planté est remplacé, jamais suivi", () => {
  const { base, dir, idx } = freshIndex();
  const victim = path.join(base, "victime");
  writeFileSync(victim, "INTACT\n");
  symlinkSync(victim, path.join(dir, "C1"));
  idx.write("C1", "R");
  assert.equal(lstatSync(path.join(dir, "C1")).isFile(), true);
  assert.equal(readFileSync(victim, "utf8"), "INTACT\n");
  assert.equal(readFileSync(path.join(dir, "C1"), "utf8"), "R\n");
});

test("20 écritures de la même entrée : contenu valide, aucun fichier temporaire", () => {
  const { dir } = freshIndex();
  for (let i = 0; i < 20; i++) createSessionIndex(dir).write("C1", "R");
  assert.equal(readFileSync(path.join(dir, "C1"), "utf8"), "R\n");
  assert.deepEqual(readdirSync(dir).filter((f) => f.endsWith(".tmp")), []);
});

test("prune : supprime entrée et temporaire de 8 jours, garde 6 jours, ne touche rien d'autre", () => {
  const { dir, idx } = freshIndex();
  const day = 24 * 3600;
  const old = (n, d) => { writeFileSync(path.join(dir, n), "R\n"); const t = Date.now() / 1000 - d * day; utimesSync(path.join(dir, n), t, t); };
  old("OLD", 8);
  old(".OLD.123.abcd1234.tmp", 8);
  old("KEEP", 6);
  old("NOTES.txt", 30);
  mkdirSync(path.join(dir, "SOUSDOSSIER"));
  const t = Date.now() / 1000 - 30 * day;
  utimesSync(path.join(dir, "SOUSDOSSIER"), t, t);
  assert.equal(idx.prune(), 2);
  assert.deepEqual(readdirSync(dir).sort(), ["KEEP", "NOTES.txt", "SOUSDOSSIER"]);
});

test("prune ne lève jamais (dossier absent)", () => {
  assert.equal(createSessionIndex(path.join(tmp(), "nope")).prune(), 0);
});
