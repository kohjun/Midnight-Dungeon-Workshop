// tools/cinematics/layers.js
// 시네마틱 그리기 대상: 원화 평면(paint — 깊이 변위 · 밝은 곳 맥동 · 점 조명 · 소용돌이 · 점화 파동) · 스프라이트 · 파티클(인스턴스
// 사각형, 시간으로만 위치를 계산해 결정론적이고 주기적) · 번개 리본. 모든 시간 값은 장면이 매 프레임 uniform 으로 넣는다.
import * as THREE from "three";
import { planeSize, rng, SPRITES } from "./kit.js";

const MAX_LIGHTS = 8;

const PAINT_VERT = `uniform sampler2D tDepth; uniform float uDepthScale; varying vec2 vUv;
void main(){ vUv = uv; vec3 p = position;
  #ifdef USE_DEPTH
  p.z += texture2D(tDepth, uv).r * uDepthScale;
  #endif
  gl_Position = projectionMatrix * modelViewMatrix * vec4(p, 1.0); }`;
const PAINT_FRAG = `uniform sampler2D tMap; uniform float uTime, uAlpha, uExposure;
uniform vec3 uTint;
uniform vec4 uGlow; uniform vec3 uGlowColor; uniform float uGlowKind, uGlowFlicker;   // uGlow = (lo, hi, strength, 0)
uniform vec4 uLights[${MAX_LIGHTS}]; uniform vec4 uLightColors[${MAX_LIGHTS}];      // (u, v, radius, aspect) / (rgb, strength)
uniform vec4 uSwirl; uniform vec4 uSwirl2; uniform vec3 uSwirlColor;              // (u, v, rx, ry) / (angle, glow, 0, 0)
uniform vec4 uWave;                                                                 // (u, v, radius, width) — 점화 파동
uniform float uDesat; uniform vec3 uCool;
varying vec2 vUv;
float hash(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p){ vec2 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f);
  return mix(mix(hash(i), hash(i+vec2(1,0)), f.x), mix(hash(i+vec2(0,1)), hash(i+vec2(1,1)), f.x), f.y); }
void main(){
  vec2 uv = vUv;
  // 소용돌이: 타원 안쪽일수록 많이 돈다
  vec2 sd = (uv - uSwirl.xy) / max(uSwirl.zw, vec2(1e-4)); float sr = length(sd);
  if (uSwirl.z > 0.0 && sr < 1.0) {
    float a = uSwirl2.x * pow(1.0 - sr, 2.0);
    vec2 rot = vec2(cos(a) * sd.x - sin(a) * sd.y, sin(a) * sd.x + cos(a) * sd.y);
    uv = uSwirl.xy + rot * uSwirl.zw;
  }
  vec4 tex = texture2D(tMap, uv);
  vec3 c = tex.rgb;
  float lum = dot(c, vec3(0.2126, 0.7152, 0.0722));
  c = mix(c, vec3(lum) * uCool, uDesat);
  // 밝은 곳 맥동 (원화의 촛불 · 창 · 마력선 같은 빛나는 자리)
  vec3 s = tex.rgb; float key = 0.0;
  if (uGlowKind < 0.5) key = lum;                                                   // 밝기
  else if (uGlowKind < 1.5) key = s.r - s.b * 0.9 + (s.g - s.b) * 0.3;              // 따뜻한 불빛
  else if (uGlowKind < 2.5) key = (s.r + s.b) * 0.5 - s.g * 0.9;                    // 보랏빛 마력
  else key = s.r * 0.6 + s.g * 0.5 - s.b * 1.1;                                    // 황금
  float glow = smoothstep(uGlow.x, uGlow.y, key) * uGlow.z;
  if (uWave.z > -1.0) {
    vec2 wd = (vUv - uWave.xy) * vec2(1.78, 1.0); float dist = length(wd);
    float lit = smoothstep(uWave.z, uWave.z - uWave.w, dist);
    float front = exp(-pow((dist - uWave.z) / max(uWave.w * 0.5, 1e-3), 2.0));
    glow *= lit + front * 2.5;
  }
  float fl = 1.0 + uGlowFlicker * (vnoise(vec2(uTime * 7.0, vUv.y * 9.0)) - 0.5) * 2.0;
  c += uGlowColor * glow * fl * tex.rgb * 2.0;
  for (int i = 0; i < ${MAX_LIGHTS}; i++) {
    vec4 L = uLights[i]; if (L.z <= 0.0) continue;
    vec2 ld = (vUv - L.xy) * vec2(L.w, 1.0); float k = exp(-dot(ld, ld) / (L.z * L.z));
    c += uLightColors[i].rgb * uLightColors[i].a * k * (0.35 + tex.rgb);
  }
  if (uSwirl.z > 0.0 && sr < 1.0) {
    float n = vnoise(vec2(atan(sd.y, sd.x) * 3.0 + uSwirl2.x * 0.3, sr * 6.0 - uTime * 1.5));
    c += uSwirlColor * uSwirl2.y * smoothstep(1.0, 0.1, sr) * (0.4 + n);
  }
  gl_FragColor = vec4(c * uTint * uExposure, tex.a * uAlpha);
}`;

// 원화 평면 (cover 크기, z = 0). opts.depth = 깊이 텍스처 · depthScale
export function paint(tex, opts = {}) {
    const aspect = tex.image.width / tex.image.height;
    const size = planeSize(aspect);
    const seg = opts.depth ? [256, 144] : [1, 1];
    const geo = new THREE.PlaneGeometry(size.w, size.h, seg[0], seg[1]);
    const u = (v) => ({ value: v });
    const lights = [], colors = [];
    for (let i = 0; i < MAX_LIGHTS; i++) { lights.push(new THREE.Vector4()); colors.push(new THREE.Vector4()); }
    const mat = new THREE.ShaderMaterial({
        vertexShader: PAINT_VERT, fragmentShader: PAINT_FRAG, transparent: opts.transparent === true,
        defines: opts.depth ? { USE_DEPTH: 1 } : {},
        uniforms: {
            tMap: u(tex), tDepth: u(opts.depth || null), uDepthScale: u(opts.depthScale || 0), uTime: u(0), uAlpha: u(1),
            uExposure: u(1), uTint: u(new THREE.Vector3(1, 1, 1)), uGlow: u(new THREE.Vector4(1, 2, 0, 0)),
            uGlowColor: u(new THREE.Vector3(1, 0.7, 0.4)), uGlowKind: u(0), uGlowFlicker: u(0),
            uLights: u(lights), uLightColors: u(colors), uSwirl: u(new THREE.Vector4()), uSwirl2: u(new THREE.Vector4()),
            uSwirlColor: u(new THREE.Vector3(0.6, 0.3, 1)), uWave: u(new THREE.Vector4(0, 0, -2, 0.1)), uDesat: u(0),
            uCool: u(new THREE.Vector3(1, 1, 1)),
        },
    });
    const mesh = new THREE.Mesh(geo, mat);
    mesh.position.z = opts.z || 0;
    const U = mat.uniforms;
    const api = {
        mesh, size, u: U,
        glow(kind, lo, hi, strength, color, flicker = 0.3) {
            U.uGlowKind.value = { lum: 0, warm: 1, purple: 2, gold: 3 }[kind];
            U.uGlow.value.set(lo, hi, strength, 0);
            U.uGlowColor.value.fromArray(color);
            U.uGlowFlicker.value = flicker;
        },
        light(i, uvx, uvy, radius, color, strength) {
            U.uLights.value[i].set(uvx, 1 - uvy, radius, aspect);     // 그림 좌표는 아래로 +, 평면 uv 는 위로 +
            U.uLightColors.value[i].set(color[0], color[1], color[2], strength);
        },
        swirl(uvx, uvy, rx, ry, angle, glow, color) {
            U.uSwirl.value.set(uvx, 1 - uvy, rx, ry);
            U.uSwirl2.value.set(angle, glow, 0, 0);
            if (color) U.uSwirlColor.value.fromArray(color);
        },
        wave(uvx, uvy, radius, width) { U.uWave.value.set(uvx, 1 - uvy, radius, width); },
        set(time, fields = {}) {
            U.uTime.value = time;
            if (fields.alpha !== undefined) U.uAlpha.value = fields.alpha;
            if (fields.exposure !== undefined) U.uExposure.value = fields.exposure;
            if (fields.tint) U.uTint.value.fromArray(fields.tint);
            if (fields.desat !== undefined) U.uDesat.value = fields.desat;
            if (fields.cool) U.uCool.value.fromArray(fields.cool);
        },
    };
    return api;
}

// ── 스프라이트 (발 기준 아래 가운데) ─────────────────────────
const SPRITE_FRAG = `uniform sampler2D tMap; uniform float uAlpha, uFlash, uDissolve, uSeed; uniform vec3 uTint, uFlashColor; varying vec2 vUv;
float hash(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7)) + uSeed) * 43758.5453); }
float vnoise(vec2 p){ vec2 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f);
  return mix(mix(hash(i), hash(i+vec2(1,0)), f.x), mix(hash(i+vec2(0,1)), hash(i+vec2(1,1)), f.x), f.y); }
void main(){ vec4 t = texture2D(tMap, vUv); float n = vnoise(vUv * 9.0) * 0.7 + vnoise(vUv * 27.0) * 0.3;
  if (n < uDissolve) discard;
  float edge = smoothstep(uDissolve + 0.08, uDissolve, n) * step(0.001, uDissolve);
  vec3 c = mix(t.rgb * uTint, uFlashColor, uFlash);
  c = mix(c, vec3(0.9, 0.35, 1.0) * 2.0, edge);
  gl_FragColor = vec4(c, t.a * uAlpha); if (gl_FragColor.a < 0.01) discard; }`;
export function sprite(tex, height, opts = {}) {
    const aspect = tex.image.width / tex.image.height;
    const geo = new THREE.PlaneGeometry(height * aspect, height);
    geo.translate(0, height / 2, 0);
    const u = (v) => ({ value: v });
    const mat = new THREE.ShaderMaterial({
        vertexShader: "varying vec2 vUv; void main(){ vUv = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0); }",
        fragmentShader: SPRITE_FRAG, transparent: true, depthWrite: false,
        uniforms: { tMap: u(tex), uAlpha: u(1), uFlash: u(0), uDissolve: u(0), uSeed: u(opts.seed || 0),
            uTint: u(new THREE.Vector3(1, 1, 1)), uFlashColor: u(new THREE.Vector3(1, 1, 1)) },
    });
    const mesh = new THREE.Mesh(geo, mat);
    mesh.renderOrder = opts.order || 2;
    return { mesh, u: mat.uniforms, width: height * aspect, height };
}

// ── 파티클 (인스턴스 사각형) ─────────────────────────────────
// 각 입자 = 씨앗 4개. 나이 = fract((t + 오프셋) / 수명) — 시각만으로 정해지고, 수명을 L / n 으로 맞추면 주기 L 로 돈다.
const PARTICLE_VERT = `attribute vec4 aSeed; attribute vec4 aSeed2;
uniform float uTime, uLife, uLifeJitter, uRate, uSize, uSizeJitter, uStretch, uSpin, uTurb, uTurbFreq, uGrowth, uAlign, uStart, uOneShot, uRadial;
uniform vec3 uCenter, uBox, uVel, uSpread, uAccel; uniform float uEllipse;
varying vec2 vUv; varying float vAge, vAlpha, vSeed;
void main(){
  float life = uLife * (1.0 - uLifeJitter * aSeed.w);
  float age = uOneShot > 0.5 ? (uTime - uStart) / life : fract(uTime / life + aSeed.x);
  float alive = uOneShot > 0.5 ? step(0.0, age) * step(age, 1.0) : 1.0;
  age = clamp(age, 0.0, 1.0);
  float born = step(aSeed2.w, uRate) * alive;
  vec3 start = uCenter + (aSeed.yzw * 2.0 - 1.0) * uBox;
  if (uEllipse > 0.5) { float a = aSeed.y * 6.2831; float r = sqrt(aSeed.z); start = uCenter + vec3(cos(a) * r * uBox.x, sin(a) * r * uBox.y, (aSeed.w * 2.0 - 1.0) * uBox.z); }
  vec2 rd = vec2(cos(aSeed2.z * 6.2831), sin(aSeed2.z * 6.2831)) * (0.35 + 0.65 * aSeed2.x);
  vec3 vel = uVel + (aSeed2.xyz * 2.0 - 1.0) * uSpread + vec3(rd * uRadial, 0.0);
  float tt = age * life;
  vec3 p = start + vel * tt + 0.5 * uAccel * tt * tt;
  float ph = aSeed2.x * 40.0;
  p.x += uTurb * (sin(tt * uTurbFreq + ph) + 0.5 * sin(tt * uTurbFreq * 2.3 + ph * 1.7));
  p.y += uTurb * 0.6 * cos(tt * uTurbFreq * 1.3 + ph * 0.7);
  float size = uSize * (1.0 - uSizeJitter * aSeed2.y) * mix(1.0, age * 2.0, uGrowth);
  vec3 dir = vel + uAccel * tt; float sp = length(dir.xy);
  vec2 q = position.xy * size;
  if (uAlign > 0.5 && sp > 1e-4) { vec2 d = dir.xy / sp; q.x *= 1.0 + uStretch * sp; q = vec2(q.x * d.x - q.y * d.y, q.x * d.y + q.y * d.x); }
  else { float a = (aSeed2.z - 0.5) * 6.28 + uSpin * tt * (aSeed2.y - 0.5) * 2.0; q = vec2(q.x * cos(a) - q.y * sin(a), q.x * sin(a) + q.y * cos(a)); }
  vec4 mv = modelViewMatrix * vec4(p, 1.0); mv.xy += q;
  gl_Position = projectionMatrix * mv;
  vUv = uv; vAge = age; vSeed = aSeed2.y; vAlpha = born;
}`;
const PARTICLE_FRAG = `uniform sampler2D tMap; uniform vec3 uColor, uColor2; uniform float uOpacity, uFadeIn, uFadeOut, uTime, uTwinkle;
varying vec2 vUv; varying float vAge, vAlpha, vSeed;
void main(){ vec4 t = texture2D(tMap, vUv);
  float a = smoothstep(0.0, uFadeIn, vAge) * smoothstep(1.0, 1.0 - uFadeOut, vAge) * vAlpha * uOpacity;
  a *= 1.0 - uTwinkle * 0.5 * (1.0 + sin(uTime * (6.0 + vSeed * 9.0) + vSeed * 40.0));
  vec3 c = mix(uColor, uColor2, vAge);
  gl_FragColor = vec4(c * t.rgb, t.a * a); if (gl_FragColor.a < 0.003) discard; }`;
export function particles(o) {
    const count = o.count || 100;
    const base = new THREE.PlaneGeometry(1, 1);
    const geo = new THREE.InstancedBufferGeometry();
    geo.index = base.index;
    geo.setAttribute("position", base.getAttribute("position"));
    geo.setAttribute("uv", base.getAttribute("uv"));
    const r = rng(o.seed || 1);
    const s1 = new Float32Array(count * 4), s2 = new Float32Array(count * 4);
    for (let i = 0; i < count * 4; i++) { s1[i] = r(); s2[i] = r(); }
    for (let i = 0; i < count; i++) s1[i * 4] = (i + r() * 0.8) / count;      // 나이 오프셋을 고르게 (뭉치지 않게)
    geo.setAttribute("aSeed", new THREE.InstancedBufferAttribute(s1, 4));
    geo.setAttribute("aSeed2", new THREE.InstancedBufferAttribute(s2, 4));
    geo.instanceCount = count;
    const v3 = (a, d = [0, 0, 0]) => new THREE.Vector3().fromArray(a || d);
    const u = (v) => ({ value: v });
    const mat = new THREE.ShaderMaterial({
        vertexShader: PARTICLE_VERT, fragmentShader: PARTICLE_FRAG, transparent: true, depthWrite: false, depthTest: o.depthTest === true,
        blending: o.blend === "normal" ? THREE.NormalBlending : THREE.AdditiveBlending,
        uniforms: {
            tMap: u(SPRITES[o.texture || "soft"]), uTime: u(0), uLife: u(o.life || 2), uLifeJitter: u(o.lifeJitter ?? 0),
            uRate: u(o.rate ?? 1), uSize: u(o.size || 0.1), uSizeJitter: u(o.sizeJitter ?? 0.5), uStretch: u(o.stretch || 0),
            uSpin: u(o.spin || 0), uTurb: u(o.turb || 0), uTurbFreq: u(o.turbFreq || 1), uGrowth: u(o.growth || 0),
            uAlign: u(o.align ? 1 : 0), uCenter: u(v3(o.center)), uBox: u(v3(o.box, [1, 1, 0])), uVel: u(v3(o.vel)),
            uSpread: u(v3(o.spread)), uAccel: u(v3(o.accel)), uEllipse: u(o.ellipse ? 1 : 0),
            uColor: u(v3(o.color, [1, 1, 1])), uColor2: u(v3(o.color2 || o.color, [1, 1, 1])), uOpacity: u(o.opacity ?? 1),
            uFadeIn: u(o.fadeIn ?? 0.15), uFadeOut: u(o.fadeOut ?? 0.3), uTwinkle: u(o.twinkle || 0),
            uStart: u(-1e6), uOneShot: u(o.oneShot ? 1 : 0), uRadial: u(o.radial || 0),
        },
    });
    const mesh = new THREE.Mesh(geo, mat);
    mesh.frustumCulled = false;
    mesh.renderOrder = o.order || 5;
    return { mesh, u: mat.uniforms,
        set(t, rate) { mat.uniforms.uTime.value = t; if (rate !== undefined) mat.uniforms.uRate.value = rate; },
        fire(start) { mat.uniforms.uStart.value = start; } };       // oneShot: start 시각에 한 번 터진다
}
// 수명을 주기 L 에 맞춘다 (L / n — 루프 클립이 이어지게)
export const periodic = (life, L) => L / Math.max(1, Math.round(L / life));

// ── 번개 리본: 중점 변위로 만든 꺾은선 + 가지, 가산 혼합 ─────
const BOLT_FRAG = `uniform vec3 uColor; uniform float uAlpha; varying vec2 vUv;
void main(){ float x = abs(vUv.y - 0.5) * 2.0; float core = smoothstep(0.35, 0.0, x); float halo = smoothstep(1.0, 0.0, x);
  gl_FragColor = vec4(mix(uColor, vec3(1.0), core) * (core * 2.5 + halo * 0.8), (core + halo * 0.5) * uAlpha); }`;
function zigzag(r, a, b, depth, rough) {
    let pts = [a, b];
    for (let d = 0; d < depth; d++) {
        const next = [pts[0]];
        for (let i = 1; i < pts.length; i++) {
            const p = pts[i - 1], q = pts[i];
            const dx = q.x - p.x, dy = q.y - p.y, len = Math.hypot(dx, dy);
            const off = (r() - 0.5) * len * rough;
            next.push(new THREE.Vector2((p.x + q.x) / 2 - (dy / len) * off, (p.y + q.y) / 2 + (dx / len) * off), q);
        }
        pts = next;
    }
    return pts;
}
function ribbon(pts, width, taper = true) {
    const pos = [], uv = [], idx = [];
    for (let i = 0; i < pts.length; i++) {
        const p = pts[i], q = pts[Math.min(i + 1, pts.length - 1)], o = pts[Math.max(i - 1, 0)];
        const dx = q.x - o.x, dy = q.y - o.y, len = Math.hypot(dx, dy) || 1;
        const w = width * (taper ? 1 - (i / pts.length) * 0.7 : 1);
        pos.push(p.x - (dy / len) * w, p.y + (dx / len) * w, 0, p.x + (dy / len) * w, p.y - (dx / len) * w, 0);
        uv.push(i / (pts.length - 1), 0, i / (pts.length - 1), 1);
        if (i > 0) { const k = i * 2; idx.push(k - 2, k - 1, k, k - 1, k + 1, k); }
    }
    const geo = new THREE.BufferGeometry();
    geo.setAttribute("position", new THREE.Float32BufferAttribute(pos, 3));
    geo.setAttribute("uv", new THREE.Float32BufferAttribute(uv, 2));
    geo.setIndex(idx);
    return geo;
}
export function bolt(seed, from, to, opts = {}) {
    const r = rng(seed);
    const group = new THREE.Group();
    const mat = new THREE.ShaderMaterial({
        vertexShader: "varying vec2 vUv; void main(){ vUv = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0); }",
        fragmentShader: BOLT_FRAG, transparent: true, depthWrite: false, depthTest: false, blending: THREE.AdditiveBlending,
        uniforms: { uColor: { value: new THREE.Vector3().fromArray(opts.color || [0.7, 0.55, 1]) }, uAlpha: { value: 0 } },
    });
    const a = new THREE.Vector2(from[0], from[1]), b = new THREE.Vector2(to[0], to[1]);
    const main = zigzag(r, a, b, opts.depth || 6, opts.rough ?? 0.45);
    group.add(new THREE.Mesh(ribbon(main, opts.width || 0.05), mat));
    for (let k = 0; k < (opts.branches ?? 3); k++) {
        const i = 2 + Math.floor(r() * (main.length * 0.6));
        const p = main[i], dir = b.clone().sub(a);
        const end = p.clone().add(dir.multiplyScalar(0.25 + r() * 0.25).rotateAround(new THREE.Vector2(), (r() - 0.5) * 1.6));
        group.add(new THREE.Mesh(ribbon(zigzag(r, p, end, 4, 0.5), (opts.width || 0.05) * 0.55), mat));
    }
    group.position.z = opts.z || 0.5;
    group.renderOrder = 8;
    return { group, u: mat.uniforms };
}
