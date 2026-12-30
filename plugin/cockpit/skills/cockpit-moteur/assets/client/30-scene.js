// 30-scene.js — le rendu, le sol de poussière et les deux brins. Repris de la maquette « cockpit-3d ».
const { EffectComposer, RenderPass, UnrealBloomPass, OutputPass } = VFTrois;
const $ = (id) => document.getElementById(id);
const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[c]);
const MOTS = { fait: "Terminé", cours: "En cours", venir: "À venir" };
const depart = JSON.parse($("donnees").textContent);
const reduit = matchMedia("(prefers-reduced-motion: reduce)").matches;
const etat = { choix: null, plat: false, pli: 0, croit: 1.05, mode: null, visite: -1, survol: null, temps: 0 };
let M; // le modèle courant : étapes, astres et géométrie de l'hélice

// ---------------------------------------------------------------- Rendu
const rendu = new THREE.WebGLRenderer({ antialias: true, powerPreference: "high-performance" }); // sans WebGL : erreur ici, la liste reste affichée
rendu.toneMapping = THREE.ACESFilmicToneMapping;
document.body.prepend(rendu.domElement);
const toile = rendu.domElement;
const scene = new THREE.Scene();
scene.background = new THREE.Color(0x010208);
const FOV = 42,
  TAN = Math.tan(THREE.MathUtils.degToRad(FOV / 2));
const camera = new THREE.PerspectiveCamera(FOV, 1, 0.1, 900);
const composeur = new EffectComposer(rendu);
composeur.addPass(new RenderPass(scene, camera));
const bloom = new UnrealBloomPass(new THREE.Vector2(1, 1), 0.6, 0.5, 0.34);
composeur.addPass(bloom);
composeur.addPass(new OutputPass());
const etoiles = [coucheEtoiles(scene, 8000, 330, 440, 1.6, 0.6), coucheEtoiles(scene, 1500, 170, 260, 1.5, 0.6)];

// Le sol d'où part le projet : un disque de poussière, au pied de l'hélice.
const sol = (() => {
  const n = 26000,
    p = new Float32Array(n * 3),
    c = new Float32Array(n * 3),
    t = new Float32Array(n);
  const g = () => (Math.random() + Math.random() + Math.random() - 1.5) / 1.5;
  const chaud = new THREE.Color(1, 0.66, 0.42),
    froid = new THREE.Color(0.36, 0.46, 0.85),
    x = new THREE.Color();
  for (let i = 0; i < n; i++) {
    const r = 2 - Math.log(1 - Math.random() * 0.98) * 13,
      th = Math.random() < 0.4 ? Math.random() * 6.283 : (i % 2) * Math.PI + Math.log(r) * 1.5 + g() * 0.8;
    p.set([Math.cos(th) * r, g() * (0.5 + r * 0.05), Math.sin(th) * r], i * 3);
    x.copy(chaud).lerp(froid, borne((r - 5) / 26));
    c.set([x.r, x.g, x.b], i * 3);
    t[i] = Math.random();
  }
  const geo = new THREE.BufferGeometry();
  geo.setAttribute("position", new THREE.BufferAttribute(p, 3));
  geo.setAttribute("aC", new THREE.BufferAttribute(c, 3));
  geo.setAttribute("aT", new THREE.BufferAttribute(t, 1));
  const pts = new THREE.Points(
    geo,
    new THREE.ShaderMaterial({
      transparent: true,
      depthWrite: false,
      blending: THREE.AdditiveBlending,
      uniforms: { uDensite: DENSITE, uTemps: { value: 0 }, uForce: { value: 1 } },
      vertexShader: `uniform float uDensite; attribute vec3 aC; attribute float aT; uniform float uTemps; varying vec3 vC; varying float vA;
      void main(){ vec4 mv = modelViewMatrix * vec4(position, 1.0); vC = aC; float r = length(position.xz);
        vA = (0.6 + 0.4 * sin(uTemps * (0.4 + aT) + aT * 60.0)) * smoothstep(60.0, 14.0, r);
        gl_PointSize = uDensite * (0.6 + pow(aT, 6.0) * 2.2) * clamp(130.0 / -mv.z, 0.6, 2.4); gl_Position = projectionMatrix * mv; }`,
      fragmentShader: `uniform float uForce; varying vec3 vC; varying float vA; void main(){ float d = length(gl_PointCoord - 0.5); if (d > 0.5) discard;
      gl_FragColor = vec4(vC, pow(1.0 - d * 2.0, 1.8) * vA * 0.34 * uForce); }`,
    }),
  );
  scene.add(pts);
  return pts;
})();

const CHAUD_FROID = ["#ff8a5c", "#f4b844", "#2ad0e6", "#4f8dff", "#a274ff"].map((c) => new THREE.Color(c));
const teinte = (t) => {
  const x = borne(t) * (CHAUD_FROID.length - 1),
    i = Math.min(CHAUD_FROID.length - 2, Math.floor(x));
  return x - i < 0.001
    ? CHAUD_FROID[i].clone()
    : x - i > 0.999
      ? CHAUD_FROID[i + 1].clone()
      : CHAUD_FROID[i].clone().lerpHSL(CHAUD_FROID[i + 1], x - i);
};
const polaire = (y, th, R, cible) => cible.set(Math.cos(th) * R, y, Math.sin(th) * R);
const attributs = (n) => {
  const g = new THREE.BufferGeometry();
  g.setAttribute("position", new THREE.BufferAttribute(new Float32Array(n * 3), 3));
  g.setAttribute("color", new THREE.BufferAttribute(new Float32Array(n * 3), 3));
  return g;
};
const lignes = (n) => {
  const l = new THREE.LineSegments(
    attributs(n),
    new THREE.LineBasicMaterial({ vertexColors: true, transparent: true, blending: THREE.AdditiveBlending, depthWrite: false }),
  );
  l.frustumCulled = false;
  return l;
};
const points = (n, taille) => {
  const p = new THREE.Points(
    attributs(n),
    new THREE.PointsMaterial({ map: HALO, size: taille, vertexColors: true, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending }),
  );
  p.frustumCulled = false;
  return p;
};
let monde = null,
  brins,
  barreaux,
  plans,
  cercle;

// Les deux brins : des fibres torsadées. Au-delà d'aujourd'hui la matière s'éclaircit et se disperse. À plat, le brin du travail
// devient le trait qui relie les phases d'une colonne ; celui de la mémoire s'efface.
function creerBrins() {
  const FIBRES = 6,
    parBrin = Math.round(5700 * M.tours),
    nb = parBrin * 2,
    Y = M.jour.y,
    sommet = M.haut + M.depasse;
  const pos = new Float32Array(nb * 3),
    col = new Float32Array(nb * 3),
    aU = new Float32Array(nb),
    aT = new Float32Array(nb),
    aP = new Float32Array(nb * 3),
    aF = new Float32Array(nb),
    ys = new Float32Array(nb),
    ref = new Int32Array(nb);
  const g = () => Math.sqrt(-2 * Math.log(Math.random() + 1e-9)) * Math.cos(6.283 * Math.random()),
    c = new THREE.Color(),
    blanc = new THREE.Color(0.85, 0.9, 1);
  for (let i = 0; i < nb; i++) {
    const brin = i < parBrin ? 0 : 1,
      y = M.bas + Math.random() * (sommet - M.bas),
      th = M.angle(y) + brin * BRIN2,
      f = i % FIBRES;
    const futur = borne((y - Y) / (sommet - Y)),
      pied = borne((y - M.bas) / 3);
    const tor = y * 1.1 + f * (6.283 / FIBRES),
      rr = (0.2 + 0.2 * Math.sin(y * 0.8 + f * 2)) * pied,
      disp = 0.05 + 1.5 * futur * futur;
    const R = RAYON * (0.55 + 0.45 * doux(pied)) + Math.cos(tor) * rr + g() * disp;
    pos.set([Math.cos(th) * R, y + Math.sin(tor) * rr + g() * disp, Math.sin(th) * R], i * 3);
    let a = 0;
    while (a < M.phases.length - 1 && M.phases[a + 1].y <= y) a++;
    ref[i] = a;
    const p = M.phases[a],
      s = M.phases[a + 1];
    c.copy(s && y - p.y > (s.y - p.y) / 2 ? s.teinte : p.teinte);
    if (brin) c.lerp(blanc, 0.55);
    col.set([c.r, c.g, c.b], i * 3);
    aU[i] = M.u(y);
    aT[i] = Math.random();
    ys[i] = y;
    aF[i] = (brin ? 0.6 : 1) * (1 - 0.72 * Math.sqrt(futur)) * (y > M.haut ? 1 - (y - M.haut) / M.depasse : 1);
  }
  const geo = new THREE.BufferGeometry();
  for (const [n, a, k] of [
    ["position", pos, 3],
    ["aC", col, 3],
    ["aP", aP, 3],
    ["aU", aU, 1],
    ["aT", aT, 1],
    ["aF", aF, 1],
  ])
    geo.setAttribute(n, new THREE.BufferAttribute(a, k)); // aP : cible à plat (x, y, force)
  const mat = new THREE.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    blending: THREE.AdditiveBlending,
    uniforms: {
      uDensite: DENSITE,
      uTemps: { value: 0 },
      uPli: { value: 0 },
      uCroit: { value: 1.05 },
      uJour: { value: M.u(Y) },
      uForce: { value: 1 },
      uOndes: { value: 15 * M.tours },
    },
    vertexShader: `uniform float uDensite; attribute vec3 aC; attribute float aU; attribute float aT; attribute float aF; attribute vec3 aP;
      uniform float uTemps; uniform float uPli; uniform float uCroit; uniform float uJour; uniform float uOndes; varying vec3 vC; varying float vA;
      void main(){
        float p = smoothstep(0.0, 1.0, clamp(uPli * 1.6 - aU * 0.6, 0.0, 1.0));
        vec4 mv = modelViewMatrix * vec4(mix(position, vec3(aP.xy, 0.0), p), 1.0);
        float onde = pow(0.5 + 0.5 * sin(aU * uOndes - uTemps * 0.9), 10.0) * step(aU, uJour);
        vC = mix(aC, vec3(1.0), onde * 0.45);
        float tete = exp(-pow((aU - uCroit) / 0.012, 2.0)) * step(uCroit, 1.0);
        vA = aF * (0.55 + 0.25 * sin(uTemps * (0.4 + aT) + aT * 60.0) + 0.7 * onde + tete) * smoothstep(uCroit + 0.004, uCroit - 0.01, aU);
        vA = mix(vA, aP.z, p);
        gl_PointSize = uDensite * (0.75 + pow(aT, 5.0) * 2.2) * clamp(120.0 / -mv.z, 0.8, 3.0); gl_Position = projectionMatrix * mv; }`,
    fragmentShader: `uniform float uForce; varying vec3 vC; varying float vA; void main(){ float d = length(gl_PointCoord - 0.5); if (d > 0.5) discard;
      gl_FragColor = vec4(vC, pow(1.0 - d * 2.0, 1.6) * vA * uForce); }`,
  });
  const pts = new THREE.Points(geo, mat);
  pts.frustumCulled = false;
  monde.add(pts);
  return { mat, ys, ref, aP, parBrin, nb, attribut: geo.attributes.aP };
}
// Barreaux : un trait entre la phase et sa mémoire, et un grain de lumière par plan, allumé quand il est fait.
function creerPlans() {
  for (const x of plans ?? []) {
    monde.remove(x);
    x.geometry.dispose();
    x.material.dispose();
  }
  const grains = M.phases.flatMap((p) =>
    Array.from({ length: Math.min(p.total, 24) }, (_, k) => ({ p, t: (k + 1) / (Math.min(p.total, 24) + 1), fait: k < p.faits })),
  );
  plans = [true, false].map((fait) => {
    const l = grains.filter((g) => g.fait === fait),
      pts = points(l.length, fait ? 1.25 : 0.7);
    pts.userData.l = l;
    monde.add(pts);
    return pts;
  });
}
