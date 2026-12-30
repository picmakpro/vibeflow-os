// 10-matiere.js — la matière de l'hélice : étoiles et corps de particules (page client du cockpit).
// Les fichiers de ce dossier sont concaténés dans l'ordre, dans une seule fonction, par vf-cockpit-client-page.mjs ; THREE est VFTrois (vendor/three).
const THREE = VFTrois;
// gl_PointSize compte en pixels physiques : sans ce facteur, tout est deux fois plus fin sur un écran Retina.
// Un seul objet partagé par tous les matériaux : la densité peut changer en route (autre écran, machine lente).
const DENSITE = { value: 1 };

function canvasTexture(dessin, taille = 128) {
  const c = document.createElement("canvas");
  c.width = c.height = taille;
  dessin(c.getContext("2d"), taille);
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  return t;
}
const HALO = canvasTexture((g, s) => {
  const d = g.createRadialGradient(s / 2, s / 2, 0, s / 2, s / 2, s / 2);
  d.addColorStop(0, "rgba(255,255,255,1)");
  d.addColorStop(0.2, "rgba(255,255,255,0.45)");
  d.addColorStop(0.5, "rgba(255,255,255,0.1)");
  d.addColorStop(1, "rgba(255,255,255,0)");
  g.fillStyle = d;
  g.fillRect(0, 0, s, s);
});

function coucheEtoiles(scene, n, rMin, rMax, taille, alpha) {
  const p = new Float32Array(n * 3),
    t = new Float32Array(n),
    col = new Float32Array(n * 3);
  for (let i = 0; i < n; i++) {
    const r = rMin + Math.random() * (rMax - rMin),
      z = Math.random() * 2 - 1,
      ph = Math.random() * Math.PI * 2,
      q = Math.sqrt(1 - z * z);
    p.set([r * q * Math.cos(ph), r * z, r * q * Math.sin(ph)], i * 3);
    t[i] = Math.random();
    const u = Math.random();
    col.set(u < 0.15 ? [1.0, 0.85, 0.7] : u < 0.22 ? [0.75, 0.7, 1.0] : [0.72, 0.82, 1.0], i * 3);
  }
  const geo = new THREE.BufferGeometry();
  geo.setAttribute("position", new THREE.BufferAttribute(p, 3));
  geo.setAttribute("aT", new THREE.BufferAttribute(t, 1));
  geo.setAttribute("aC", new THREE.BufferAttribute(col, 3));
  const pts = new THREE.Points(
    geo,
    new THREE.ShaderMaterial({
      transparent: true,
      depthWrite: false,
      blending: THREE.AdditiveBlending,
      uniforms: { uDensite: DENSITE, uTemps: { value: 0 }, uTaille: { value: taille }, uAlpha: { value: alpha } },
      vertexShader: `uniform float uDensite; attribute float aT; attribute vec3 aC; uniform float uTemps; uniform float uTaille; varying float vA;
        varying vec3 vC;
      void main(){ vec4 mv = modelViewMatrix * vec4(position,1.0); vC = aC;
        vA = 0.45 + 0.55 * (0.5 + 0.5 * sin(uTemps * (0.3 + aT * 1.4) + aT * 50.0));
        gl_PointSize = uDensite * uTaille * (0.5 + aT * aT * 1.8) * (300.0 / -mv.z); gl_Position = projectionMatrix * mv; }`,
      fragmentShader: `uniform float uAlpha; varying float vA; varying vec3 vC; void main(){ float d = length(gl_PointCoord - 0.5);
      if (d > 0.5) discard; gl_FragColor = vec4(vC, vA * pow(1.0 - d * 2.0, 2.2) * uAlpha); }`,
    }),
  );
  scene.add(pts);
  return pts;
}

// Un corps de matière. uPlein le remplit de bas en haut : c'est l'avancement.
function corps(rayon, n, options) {
  const dir = new Float32Array(n * 3),
    aT = new Float32Array(n),
    aS = new Float32Array(n),
    aV = new Float32Array(n),
    aK = new Float32Array(n);
  for (let i = 0; i < n; i++) {
    const z = Math.random() * 2 - 1,
      ph = Math.random() * Math.PI * 2,
      q = Math.sqrt(1 - z * z);
    dir.set([q * Math.cos(ph), z, q * Math.sin(ph)], i * 3);
    aT[i] = Math.random();
    aS[i] = Math.random();
    aV[i] = Math.random();
    const u = Math.random();
    aK[i] = u < 0.28 ? 0 : u < 0.88 ? 1 : 2;
  }
  const geo = new THREE.BufferGeometry();
  geo.setAttribute("position", new THREE.BufferAttribute(dir, 3));
  for (const [nom, tab] of [
    ["aT", aT],
    ["aS", aS],
    ["aV", aV],
    ["aK", aK],
  ])
    geo.setAttribute(nom, new THREE.BufferAttribute(tab, 1));
  const c1 = new THREE.Color(options.couleur),
    c2 = c1.clone().offsetHSL(0.05, -0.05, 0.18);
  const mat = new THREE.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    blending: THREE.AdditiveBlending,
    uniforms: {
      uDensite: DENSITE,
      uTemps: { value: 0 },
      uRayon: { value: rayon },
      uVivant: { value: 1 },
      uTaille: { value: options.taille ?? 1 },
      uAgitation: { value: options.agitation ?? 0.3 },
      uFlux: { value: options.flux ?? 0.3 },
      uCouronne: { value: options.couronne ?? 1 },
      uC1: { value: c1 },
      uC2: { value: c2 },
      uCF: { value: new THREE.Color(options.couleurFlux ?? 0xffffff) },
      uAlpha: { value: (options.alpha ?? 1) * Math.min(1, Math.sqrt(1300 / n)) },
      uVisibilite: { value: 1 },
      uPlein: { value: options.plein ?? 1 },
    },
    vertexShader: `uniform float uDensite; attribute float aT; attribute float aS; attribute float aV; attribute float aK;
      uniform float uTemps; uniform float uRayon; uniform float uVivant; uniform float uTaille; uniform float uAgitation; uniform float uFlux;
        uniform float uCouronne; uniform float uPlein;
      varying float vA; varying float vV; varying float vK;
      void main(){
        vec3 d = normalize(position);
        float tt = uTemps * (0.35 + 0.65 * uVivant);
        float ang = tt * (0.06 + 0.32 * uAgitation) * (0.5 + 0.9 * (1.0 - abs(d.y))) + aT * 0.25;
        float ca = cos(ang), sa = sin(ang);
        d = vec3(d.x * ca - d.z * sa, d.y, d.x * sa + d.z * ca);
        float amp = (0.02 + 0.13 * uAgitation) * (0.3 + 0.7 * uVivant);
        float bruit = sin(d.x * 4.0 + tt * (0.4 + uAgitation)) * sin(d.y * 5.0 - tt * 0.55) * sin(d.z * 4.5 + tt * 0.45)
                    + 0.5 * sin(d.x * 9.0 - tt * (0.6 + uAgitation)) * sin(d.z * 8.0 + tt * 0.7 + 1.3);
        float r, alpha;
        if (aK < 0.5) { r = pow(aT, 0.5) * 0.9; alpha = 0.45; }
        else if (aK < 1.5) { r = 1.0 + amp * bruit + (aT - 0.5) * 0.06; alpha = 1.0; }
        else {
          float f = fract(tt * (0.04 + 0.08 * uAgitation) + aT * 7.0);
          float g = uFlux >= 0.0 ? f : 1.0 - f;
          r = 1.0 + amp * bruit + g * 0.6 * uCouronne;
          alpha = (uFlux >= 0.0 ? (1.0 - f) : f) * (0.25 + 0.75 * abs(uFlux));
        }
        vec4 mv = modelViewMatrix * vec4(d * r * uRayon, 1.0);
        vec3 nV = normalize((modelViewMatrix * vec4(d, 0.0)).xyz);
        float rim = 1.0 - abs(dot(nV, normalize(-mv.xyz)));
        float bord = (aK > 0.5 && aK < 1.5) ? 0.3 + 1.2 * pow(rim, 1.7) : 1.0;
        vA = alpha * bord * (0.6 + 0.4 * sin(tt * 1.4 + aT * 40.0));
        // Niveau de matière : dense dessous, presque vide au-dessus, un peu plus vif à la surface.
        float niveau = uPlein * 2.3 - 1.15, y = d.y * r + bruit * 0.05;
        if (aK < 1.5) {
          vA *= mix(1.0, aK < 0.5 ? 0.03 : 0.13, smoothstep(niveau - 0.06, niveau + 0.06, y));
          if (uPlein > 0.0 && uPlein < 1.0) vA += 0.9 * alpha * exp(-pow((y - niveau) / 0.05, 2.0));
        }
        vV = aV; vK = aK;
        gl_PointSize = uDensite * uTaille * (0.55 + pow(aS, 4.0) * 2.4) * clamp(110.0 / -mv.z, 0.8, 3.0);
        gl_Position = projectionMatrix * mv;
      }`,
    fragmentShader: `uniform vec3 uC1; uniform vec3 uC2; uniform vec3 uCF; uniform float uAlpha; uniform float uVisibilite;
      varying float vA; varying float vV; varying float vK;
      void main(){ float d = length(gl_PointCoord - 0.5); if (d > 0.5) discard;
        float k = pow(1.0 - d * 2.0, 1.6);
        vec3 c = vK > 1.5 ? uCF : mix(uC1, uC2, vV);
        c = mix(c, vec3(1.0), step(0.975, vV) * 0.6);
        gl_FragColor = vec4(c, k * vA * uAlpha * uVisibilite); }`,
  });
  const g = new THREE.Group();
  const pts = new THREE.Points(geo, mat);
  // Halo : le volume lumineux autour de la matière (donne la masse sans faire une boule pleine).
  const halo = new THREE.Sprite(
    new THREE.SpriteMaterial({
      map: HALO,
      color: c1,
      transparent: true,
      opacity: options.halo ?? 0.22,
      depthWrite: false,
      blending: THREE.AdditiveBlending,
    }),
  );
  halo.scale.setScalar(rayon * 4.6);
  g.add(halo, pts);
  g.userData = { pts, halo, haloBase: options.halo ?? 0.22 };
  return g;
}
