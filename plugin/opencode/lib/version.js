// Garde de version du plugin V2 (P91-D-03, OCED-12) : OpenCode 2.4.0 au minimum.
export const MIN_VERSION = "2.4.0";

const FORM = /^v?(\d+)\.(\d+)\.(\d+)(?:-([0-9A-Za-z.-]+))?(?:\+[0-9A-Za-z.-]+)?$/;

export function parseVersion(s) {
  if (typeof s !== "string") return null;
  const m = FORM.exec(s.trim());
  if (!m) return null;
  return { major: Number(m[1]), minor: Number(m[2]), patch: Number(m[3]), pre: m[4] || "" };
}

function atLeastMin(v) {
  const min = parseVersion(MIN_VERSION);
  for (const k of ["major", "minor", "patch"]) {
    if (v[k] > min[k]) return true;
    if (v[k] < min[k]) return false;
  }
  // cœur exactement égal au minimum : un pré-version est antérieure (semver)
  return v.pre === "";
}

function refusal(found) {
  return (
    `VibeFlow (plugin OpenCode) refuse de se charger : version d'OpenCode trouvée « ${found} », ` +
    `minimum requis ${MIN_VERSION} (OpenCode 2). Migrer : \`opencode upgrade --major\` ` +
    `ou \`curl -fsSL https://opencode.ai/v2/install | bash\`.`
  );
}

export function checkVersion(app) {
  const raw = app && typeof app.version === "string" ? app.version : null;
  if (raw === null) return { ok: false, found: "introuvable", message: refusal("introuvable") };
  const v = parseVersion(raw);
  if (!v || !atLeastMin(v)) return { ok: false, found: raw, message: refusal(raw) };
  return { ok: true, version: raw };
}
