// tools/cinematics/post.js
// 후처리: 장면(HalfFloat · MSAA) → 밝은 곳 추출 → 3단 블러(블룸) → 색보정 · 비네트 · 그레인 · 섬광 · 먹 암전 → sRGB 출력.
// 루프 클립은 두 시각을 각각 끝까지 그린 뒤(rtA · rtB) mix 로 섞는다 (blend).
import * as THREE from "three";
import { W, H } from "./kit.js";

const VERT = "varying vec2 vUv; void main(){ vUv = uv; gl_Position = vec4(position.xy, 0.0, 1.0); }";

function pass(fragment, uniforms) {
    const mat = new THREE.ShaderMaterial({ vertexShader: VERT, fragmentShader: fragment, uniforms, depthTest: false, depthWrite: false });
    const mesh = new THREE.Mesh(new THREE.PlaneGeometry(2, 2), mat);
    const scene = new THREE.Scene();
    scene.add(mesh);
    return { scene, mat, u: mat.uniforms };
}

const BRIGHT = `uniform sampler2D tMap; uniform float uThreshold; varying vec2 vUv;
void main(){ vec3 c = texture2D(tMap, vUv).rgb; float l = max(c.r, max(c.g, c.b));
  gl_FragColor = vec4(c * smoothstep(uThreshold, uThreshold + 0.35, l), 1.0); }`;
const BLUR = `uniform sampler2D tMap; uniform vec2 uDir; varying vec2 vUv;
void main(){ vec3 s = texture2D(tMap, vUv).rgb * 0.227027;
  s += texture2D(tMap, vUv + uDir * 1.3846).rgb * 0.316216; s += texture2D(tMap, vUv - uDir * 1.3846).rgb * 0.316216;
  s += texture2D(tMap, vUv + uDir * 3.2308).rgb * 0.070270; s += texture2D(tMap, vUv - uDir * 3.2308).rgb * 0.070270;
  gl_FragColor = vec4(s, 1.0); }`;
const FINAL = `uniform sampler2D tScene, tB1, tB2, tB3; uniform float uBloom, uExposure, uSat, uVignette, uGrain, uFrame, uFade,
  uAberr, uInk; uniform vec3 uLift, uGamma, uGain, uTint, uFlashColor; uniform float uFlash; varying vec2 vUv;
float hash(vec2 p){ return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float vnoise(vec2 p){ vec2 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f);
  return mix(mix(hash(i), hash(i+vec2(1,0)), f.x), mix(hash(i+vec2(0,1)), hash(i+vec2(1,1)), f.x), f.y); }
vec3 toSRGB(vec3 c){ c = max(c, 0.0); return mix(c * 12.92, 1.055 * pow(c, vec3(1.0/2.4)) - 0.055, step(0.0031308, c)); }
void main(){
  vec2 d = (vUv - 0.5) * uAberr;
  vec3 c = vec3(texture2D(tScene, vUv + d).r, texture2D(tScene, vUv).g, texture2D(tScene, vUv - d).b);
  c += (texture2D(tB1, vUv).rgb * 0.5 + texture2D(tB2, vUv).rgb * 0.8 + texture2D(tB3, vUv).rgb * 1.1) * uBloom;
  c *= uExposure * uTint;
  float l = dot(c, vec3(0.2126, 0.7152, 0.0722)); c = mix(vec3(l), c, uSat);
  c = pow(max(c * uGain + uLift * (1.0 - c), 0.0), 1.0 / uGamma);
  c = c / (1.0 + max(c - 0.85, 0.0) * 0.7);           // 부드러운 어깨 (하이라이트가 하얗게 날아가지 않게)
  vec2 q = vUv - 0.5; q.x *= 1.2; c *= mix(1.0, smoothstep(0.85, 0.2, length(q)), uVignette);
  c = mix(c, uFlashColor, uFlash);
  vec3 s = toSRGB(c);
  s += (hash(vUv * vec2(1280.0, 720.0) + uFrame * 17.31) - 0.5) * uGrain;
  float ink = vnoise(vUv * vec2(9.0, 5.0)) * 0.6 + vnoise(vUv * vec2(31.0, 18.0)) * 0.4;     // 먹 번짐 암전
  float cover = smoothstep(ink - 0.08, ink + 0.08, uFade * 1.25 - 0.12);
  s = mix(s, vec3(0.012, 0.01, 0.014), max(cover, step(0.999, uFade)));
  gl_FragColor = vec4(s, 1.0); }`;
const BLEND = `uniform sampler2D tA, tB; uniform float uMix; varying vec2 vUv;
void main(){ gl_FragColor = vec4(mix(texture2D(tA, vUv).rgb, texture2D(tB, vUv).rgb, uMix), 1.0); }`;

export const GRADE_DEFAULT = {
    exposure: 1.0, sat: 1.0, lift: [0, 0, 0], gamma: [1, 1, 1], gain: [1, 1, 1], tint: [1, 1, 1],
    bloom: 0.55, threshold: 0.72, vignette: 0.55, grain: 0.035, aberr: 0, flash: 0, flashColor: [1, 1, 1], fade: 0,
};

export class Post {
    constructor(renderer) {
        this.renderer = renderer;
        const half = { type: THREE.HalfFloatType, minFilter: THREE.LinearFilter, magFilter: THREE.LinearFilter };
        this.rtScene = new THREE.WebGLRenderTarget(W, H, { ...half, samples: 4 });
        this.bright = new THREE.WebGLRenderTarget(W / 2, H / 2, half);
        this.levels = [2, 4, 8].map((k) => [0, 1].map(() => new THREE.WebGLRenderTarget(W / k, H / k, half)));
        this.rtA = new THREE.WebGLRenderTarget(W, H, { minFilter: THREE.LinearFilter });
        this.rtB = new THREE.WebGLRenderTarget(W, H, { minFilter: THREE.LinearFilter });
        this.cam = new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 1);
        this.pBright = pass(BRIGHT, { tMap: { value: null }, uThreshold: { value: 0.7 } });
        this.pBlur = pass(BLUR, { tMap: { value: null }, uDir: { value: new THREE.Vector2() } });
        const u = (v) => ({ value: v });
        this.pFinal = pass(FINAL, {
            tScene: u(null), tB1: u(null), tB2: u(null), tB3: u(null), uBloom: u(0), uExposure: u(1), uSat: u(1),
            uVignette: u(0), uGrain: u(0), uFrame: u(0), uFade: u(0), uAberr: u(0), uInk: u(0),
            uLift: u(new THREE.Vector3()), uGamma: u(new THREE.Vector3(1, 1, 1)), uGain: u(new THREE.Vector3(1, 1, 1)),
            uTint: u(new THREE.Vector3(1, 1, 1)), uFlashColor: u(new THREE.Vector3(1, 1, 1)), uFlash: u(0),
        });
        this.pBlend = pass(BLEND, { tA: u(null), tB: u(null), uMix: u(0) });
    }
    _draw(p, target) {
        this.renderer.setRenderTarget(target);
        this.renderer.render(p.scene, this.cam);
    }
    // 장면 하나를 끝까지 그려 target(null = 화면)에
    render(scene, camera, grade, frame, target = null) {
        const g = { ...GRADE_DEFAULT, ...grade };
        const r = this.renderer;
        r.setRenderTarget(this.rtScene);
        r.setClearColor(0x000000, 1);
        r.clear();
        r.render(scene, camera);
        this.pBright.u.tMap.value = this.rtScene.texture;
        this.pBright.u.uThreshold.value = g.threshold;
        this._draw(this.pBright, this.bright);
        let src = this.bright;
        for (const [a, b] of this.levels) {
            this.pBlur.u.tMap.value = src.texture;
            this.pBlur.u.uDir.value.set(1 / a.width, 0);
            this._draw(this.pBlur, a);
            this.pBlur.u.tMap.value = a.texture;
            this.pBlur.u.uDir.value.set(0, 1 / a.height);
            this._draw(this.pBlur, b);
            src = b;
        }
        const u = this.pFinal.u;
        u.tScene.value = this.rtScene.texture;
        [u.tB1.value, u.tB2.value, u.tB3.value] = this.levels.map((l) => l[1].texture);
        u.uBloom.value = g.bloom; u.uExposure.value = g.exposure; u.uSat.value = g.sat; u.uVignette.value = g.vignette;
        u.uGrain.value = g.grain; u.uFrame.value = frame % 997; u.uFade.value = g.fade; u.uAberr.value = g.aberr;
        u.uLift.value.fromArray(g.lift); u.uGamma.value.fromArray(g.gamma); u.uGain.value.fromArray(g.gain);
        u.uTint.value.fromArray(g.tint); u.uFlashColor.value.fromArray(g.flashColor); u.uFlash.value = g.flash;
        this._draw(this.pFinal, target);
    }
    blend(k) {
        this.pBlend.u.tA.value = this.rtA.texture;
        this.pBlend.u.tB.value = this.rtB.texture;
        this.pBlend.u.uMix.value = k;
        this._draw(this.pBlend, null);
    }
}
