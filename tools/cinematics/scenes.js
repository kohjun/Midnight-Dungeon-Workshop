// tools/cinematics/scenes.js
// 장면 공용 조각: 안개 · 구름 평면(fbm) · 빛줄기 · 결계 돔 · 초승달 검기 · 양피지 · 밀랍 인장 텍스처 · 흔들림 · 장면 뼈대.
import * as THREE from "three";
import { canvasTex, rng, clamp, osc, VIEW_W, VIEW_H } from "./kit.js";

const VERT = "varying vec2 vUv; void main(){ vUv = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0); }";
const NOISE = `float hash(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p){ vec2 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f);
  return mix(mix(hash(i), hash(i+vec2(1,0)), f.x), mix(hash(i+vec2(0,1)), hash(i+vec2(1,1)), f.x), f.y); }
float fbm(vec2 p){ float s = 0.0, a = 0.5; for (int i = 0; i < 5; i++){ s += a * vnoise(p); p = p * 2.03 + 17.1; a *= 0.5; } return s; }`;

function shaderMesh(w, h, frag, uniforms, opts = {}) {
    const mat = new THREE.ShaderMaterial({ vertexShader: VERT, fragmentShader: NOISE + frag, uniforms, transparent: true,
        depthWrite: false, depthTest: false, blending: opts.add ? THREE.AdditiveBlending : THREE.NormalBlending });
    const mesh = new THREE.Mesh(new THREE.PlaneGeometry(w, h), mat);
    mesh.renderOrder = opts.order || 3;
    return { mesh, u: mat.uniforms };
}
const v3 = (a) => new THREE.Vector3().fromArray(a);

// 안개 · 구름 띠: fbm 이 speed 로 흘러가고, 세로로 band(아래 · 위 경계)만 보인다
export function fog(o) {
    const frag = `uniform float uTime, uAlpha, uScale, uDensity; uniform vec2 uSpeed, uBand; uniform vec3 uColor; varying vec2 vUv;
void main(){ vec2 p = vUv * vec2(uScale * 1.8, uScale) + uSpeed * uTime;
  float n = fbm(p + fbm(p * 0.7 - uTime * 0.03) * 0.6);
  float band = smoothstep(uBand.x, uBand.x + 0.25, vUv.y) * smoothstep(uBand.y, uBand.y - 0.25, vUv.y);
  float edge = smoothstep(0.0, 0.08, vUv.x) * smoothstep(1.0, 0.92, vUv.x);
  gl_FragColor = vec4(uColor, smoothstep(uDensity, 1.0, n) * band * edge * uAlpha); }`;
    const m = shaderMesh(o.w || VIEW_W * 1.6, o.h || VIEW_H * 1.6, frag, {
        uTime: { value: 0 }, uAlpha: { value: o.alpha ?? 0.5 }, uScale: { value: o.scale || 3 }, uDensity: { value: o.density ?? 0.4 },
        uSpeed: { value: new THREE.Vector2().fromArray(o.speed || [0.02, 0]) }, uBand: { value: new THREE.Vector2().fromArray(o.band || [0, 1]) },
        uColor: { value: v3(o.color || [0.6, 0.6, 0.7]) },
    }, o);
    m.mesh.position.set(o.x || 0, o.y || 0, o.z || 0.3);
    return m;
}

// 빛줄기: 위(창)에서 아래로 퍼지는 부드러운 띠 몇 줄, 천천히 흔들린다 (가산)
export function shaft(o) {
    const frag = `uniform float uTime, uAlpha; uniform vec3 uColor; varying vec2 vUv;
void main(){ float x = vUv.x - 0.5; float spread = mix(0.35, 1.0, 1.0 - vUv.y);
  float beams = 0.0; for (int i = 0; i < 5; i++){ float fi = float(i); float c = (fi - 2.0) * 0.16 * spread + sin(uTime * 0.3 + fi) * 0.02;
    beams += exp(-pow((x - c) / (0.075 * spread), 2.0)) * (0.45 + 0.55 * vnoise(vec2(fi * 3.1, uTime * 0.4))); }
  beams = beams * 0.55 + exp(-pow(x / (0.3 * spread), 2.0)) * 0.6;
  float fade = smoothstep(0.0, 0.35, vUv.y) * smoothstep(1.0, 0.75, vUv.y);
  float dust = 0.85 + 0.15 * vnoise(vUv * vec2(20.0, 8.0) + vec2(0.0, uTime * 0.2));
  gl_FragColor = vec4(uColor * beams * fade * dust * uAlpha, 1.0); }`;
    const m = shaderMesh(o.w, o.h, frag, { uTime: { value: 0 }, uAlpha: { value: o.alpha ?? 0.3 }, uColor: { value: v3(o.color || [1, 0.85, 0.6]) } },
        { add: true, order: 4 });
    m.mesh.position.set(o.x, o.y, o.z ?? 0.2);
    m.mesh.rotation.z = o.angle || 0;
    return m;
}

// 결계 돔: 타원 테두리 빛 + 육각 격자 + 위로 훑는 띠, grow 0 → 1 로 아래에서 솟는다, ripple = 맞은 뒤 지난 시간
export function dome(o) {
    const frag = `uniform float uTime, uAlpha, uGrow, uRipple; uniform vec3 uColor; varying vec2 vUv;
float hexd(vec2 p){ p = abs(p); return max(dot(p, normalize(vec2(1.0, 1.732))), p.x); }
void main(){ vec2 q = vUv * 2.0 - 1.0; float r = length(q);
  if (r > 1.0 || q.y < 0.0) discard;                  // 위쪽 반 (땅에서 솟은 돔)
  float rise = smoothstep(uGrow * 1.3, uGrow * 1.3 - 0.3, q.y);
  vec2 hp = q * 7.0; hp.y *= 1.15; vec2 cell = vec2(1.0, 1.732); vec2 a = mod(hp, cell) - cell * 0.5; vec2 b = mod(hp - cell * 0.5, cell) - cell * 0.5;
  vec2 g = dot(a, a) < dot(b, b) ? a : b; float hex = smoothstep(0.47, 0.5, hexd(g));
  float rim = smoothstep(0.82, 1.0, r) * smoothstep(1.0, 0.97, r);
  float sweep = exp(-pow((vUv.y - fract(uTime * 0.25)) * 9.0, 2.0));
  float ripple = uRipple >= 0.0 ? exp(-pow((r - uRipple * 1.4) * 8.0, 2.0)) * exp(-uRipple * 2.5) : 0.0;
  float shimmer = 0.6 + 0.4 * vnoise(q * 6.0 + uTime * 0.8);
  float a2 = (rim * 1.3 + hex * 0.22 * shimmer + sweep * 0.25 + ripple * 2.0) * rise * smoothstep(1.0, 0.92, r);
  gl_FragColor = vec4(uColor * a2 * uAlpha, 1.0); }`;
    const m = shaderMesh(o.w, o.h, frag, { uTime: { value: 0 }, uAlpha: { value: 1 }, uGrow: { value: 0 }, uRipple: { value: -1 },
        uColor: { value: v3(o.color || [1, 0.8, 0.4]) } }, { add: true, order: 6 });
    m.mesh.position.set(o.x, o.y, o.z ?? 0.3);
    return m;
}

// ── 캔버스 텍스처 ────────────────────────────────────────────
export function crescentTex() {
    return canvasTex(128, (g, s) => {
        const grad = g.createRadialGradient(s * 0.42, s / 2, s * 0.1, s * 0.42, s / 2, s * 0.5);
        grad.addColorStop(0, "rgba(255,255,255,0)");
        grad.addColorStop(0.62, "rgba(255,255,255,0)");
        grad.addColorStop(0.78, "rgba(255,255,255,1)");
        grad.addColorStop(1, "rgba(255,255,255,0)");
        g.fillStyle = grad;
        g.beginPath();
        g.arc(s * 0.42, s / 2, s * 0.5, -1.25, 1.25);
        g.arc(s * 0.3, s / 2, s * 0.42, 1.2, -1.2, true);
        g.fill();
    }, false);
}
export function parchmentTex() {
    return canvasTex(1024, (g, s) => {
        const r = rng(11);
        g.fillStyle = "#cdb38a";
        g.fillRect(0, 0, s, s);
        for (let i = 0; i < 2600; i++) {             // 얼룩 · 섬유
            g.fillStyle = `rgba(${90 + r() * 60},${60 + r() * 40},${30 + r() * 20},${r() * 0.07})`;
            g.beginPath(); g.ellipse(r() * s, r() * s, 4 + r() * 40, 2 + r() * 14, r() * 3, 0, 7); g.fill();
        }
        const edge = g.createRadialGradient(s / 2, s / 2, s * 0.3, s / 2, s / 2, s * 0.72);
        edge.addColorStop(0, "rgba(60,30,10,0)");
        edge.addColorStop(1, "rgba(60,30,10,0.65)");
        g.fillStyle = edge;
        g.fillRect(0, 0, s, s);
    });
}
// 글씨 줄 마스크 (흰 = 잉크): 위에서 아래로 lines 줄, 줄마다 손글씨 같은 굴곡선
export function scriptTex() {
    return canvasTex(1024, (g, s) => {
        const r = rng(23);
        g.fillStyle = "#000";
        g.fillRect(0, 0, s, s);
        g.strokeStyle = "#fff";
        g.lineCap = "round";
        g.lineWidth = 5;
        g.beginPath(); g.moveTo(s * 0.3, s * 0.14); g.lineTo(s * 0.7, s * 0.14); g.stroke();     // 제목 줄
        g.lineWidth = 3;
        for (let line = 0; line < 9; line++) {
            const y = s * (0.24 + line * 0.07);
            let x = s * 0.14;
            const end = s * (line === 8 ? 0.5 : 0.86 - r() * 0.06);
            while (x < end) {
                const w = s * (0.02 + r() * 0.05);
                g.beginPath();
                g.moveTo(x, y);
                for (let k = 0; k <= 6; k++) g.lineTo(x + (w * k) / 6, y + Math.sin(k * 2.1 + r() * 2) * s * 0.008 - (k % 2) * s * 0.006);
                g.stroke();
                x += w + s * 0.012;
            }
        }
    }, false);
}
export function sealTex() {
    return canvasTex(256, (g, s) => {
        const r = rng(5);
        g.fillStyle = "#7a1414";
        g.beginPath();
        for (let i = 0; i <= 40; i++) {
            const a = (i / 40) * Math.PI * 2, d = s * (0.42 + r() * 0.05);
            g[i ? "lineTo" : "moveTo"](s / 2 + Math.cos(a) * d, s / 2 + Math.sin(a) * d);
        }
        g.fill();
        g.fillStyle = "#a52222";
        g.beginPath(); g.arc(s / 2, s / 2, s * 0.32, 0, 7); g.fill();
        g.strokeStyle = "#5c0d0d"; g.lineWidth = s * 0.03;
        g.beginPath(); g.arc(s / 2, s / 2, s * 0.27, 0, 7); g.stroke();
        g.fillStyle = "#5c0d0d";                    // 초승달 + 단검 (게임의 인장 문양)
        g.beginPath(); g.arc(s * 0.47, s / 2, s * 0.17, 0, 7); g.fill();
        g.fillStyle = "#a52222";
        g.beginPath(); g.arc(s * 0.53, s * 0.47, s * 0.15, 0, 7); g.fill();
        g.fillStyle = "#5c0d0d";
        g.fillRect(s * 0.58, s * 0.3, s * 0.03, s * 0.36);
        g.fillRect(s * 0.53, s * 0.58, s * 0.13, s * 0.025);
        g.fillStyle = "rgba(255,200,180,0.25)";
        g.beginPath(); g.ellipse(s * 0.38, s * 0.34, s * 0.1, s * 0.05, -0.6, 0, 7); g.fill();
    });
}
export function woodTex() {
    return canvasTex(1024, (g, s) => {
        const r = rng(3);
        g.fillStyle = "#2a170c";
        g.fillRect(0, 0, s, s);
        for (let i = 0; i < 180; i++) {
            const y = r() * s;
            g.strokeStyle = `rgba(${70 + r() * 40},${38 + r() * 20},${18 + r() * 10},${0.25 + r() * 0.3})`;
            g.lineWidth = 1 + r() * 4;
            g.beginPath(); g.moveTo(0, y);
            for (let x = 0; x <= s; x += 64) g.lineTo(x, y + Math.sin(x * 0.004 + i) * 10 + (r() - 0.5) * 3);
            g.stroke();
        }
        for (let k = 1; k < 4; k++) { g.fillStyle = "rgba(0,0,0,0.5)"; g.fillRect(0, (k * s) / 4 - 3, s, 6); }
    });
}

// ── 흔들림 · 사건 ────────────────────────────────────────────
// events = [{ t, amp, decay }] — t 이후 지수로 잦아드는 결정론적 흔들림 (단발 사건이라 루프에서는 끈다)
export function shakeAt(ctx, events) {
    if (ctx.loop) return [0, 0];
    let x = 0, y = 0;
    for (const e of events) {
        const dt = ctx.t - e.t;
        if (dt < 0 || dt > 2) continue;
        const k = e.amp * Math.exp(-dt * (e.decay || 6));
        x += k * Math.sin(dt * 71 + e.t) * 0.12;
        y += k * Math.cos(dt * 53 + e.t * 2) * 0.09;
    }
    return [x, y];
}
export function flashAt(ctx, events) {
    if (ctx.loop) return 0;
    let f = 0;
    for (const e of events) {
        const dt = ctx.t - e.t;
        if (dt >= 0 && dt < 1.2) f = Math.max(f, e.amp * Math.exp(-dt * (e.decay || 7)) * (0.7 + 0.3 * Math.sin(dt * 90)));
    }
    return clamp(f);
}
// 루프 주기로 흔들리는 카메라 숨결 (보기 좌표)
export const sway = (ctx, amp = 0.004) => [amp * osc(ctx.t, ctx.L, 1), amp * 0.7 * osc(ctx.t, ctx.L, 1, 1.9)];
