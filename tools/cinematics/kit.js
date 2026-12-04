// tools/cinematics/kit.js
// 시네마틱 공용 도구: 렌더러 · 후처리(블룸 · 색보정 · 비네트 · 그레인 · 섬광 · 암전) · 루프 섞기 · 결정론 난수 · 주기 잡음 ·
// 그림 공간 카메라 · 캔버스로 만드는 파티클/소품 텍스처. 그리기 대상은 layers.js, 장면은 intro.js · endings.js.
import * as THREE from "three";

export const W = 1280, H = 720, FPS = 30;
export const FOV = 30;
export const D0 = 10;                      // zoom 1 일 때 카메라 ~ 그림 평면 거리
export const VIEW_H = 2 * D0 * Math.tan((FOV * Math.PI) / 360);
export const VIEW_W = VIEW_H * (W / H);

// ── 난수 · 보간 ──────────────────────────────────────────────
export function rng(seed) {
    let a = seed >>> 0;
    return () => {
        a = (a + 0x6d2b79f5) >>> 0;
        let t = a;
        t = Math.imul(t ^ (t >>> 15), t | 1);
        t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
        return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
}
export const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
export const lerp = (a, b, k) => a + (b - a) * k;
export const smooth = (x) => { x = clamp(x); return x * x * (3 - 2 * x); };
export const ease = (x) => { x = clamp(x); return x < 0.5 ? 4 * x * x * x : 1 - Math.pow(-2 * x + 2, 3) / 2; };
export const easeOut = (x) => 1 - Math.pow(1 - clamp(x), 3);
export const ramp = (t, a, b) => clamp((t - a) / (b - a));
// t 시각의 키프레임 값 ({ t, ...값 } 배열, 사이는 ease 보간) — 키 이름은 첫 키에서
export function keys(list, t) {
    if (t <= list[0].t) return { ...list[0] };
    for (let i = 1; i < list.length; i++) {
        if (t <= list[i].t) {
            const a = list[i - 1], b = list[i], k = ease((t - a.t) / (b.t - a.t)), out = {};
            for (const name of Object.keys(a)) out[name] = typeof a[name] === "number" ? lerp(a[name], b[name], k) : b[name];
            return out;
        }
    }
    return { ...list[list.length - 1] };
}
// 주기 L 의 값 잡음 (cycles 칸 — 정수라 L 마다 똑같이 돈다) → 0..1
export function pnoise(t, L, cycles, seed = 0) {
    const x = ((((t / L) % 1) + 1) % 1) * cycles;
    const i = Math.floor(x), f = x - i, h = (n) => { const r = rng(((n % cycles) + cycles) % cycles * 977 + seed * 7919 + 13)(); return r; };
    return lerp(h(i), h(i + 1), smooth(f));
}
export const osc = (t, L, cycles, phase = 0) => Math.sin((2 * Math.PI * cycles * t) / L + phase);

// ── 텍스처 ───────────────────────────────────────────────────
const loader = new THREE.TextureLoader();
const cache = new Map();
export function image(path) {
    if (!cache.has(path)) {
        cache.set(path, new Promise((ok, bad) => loader.load("../../" + path, (tex) => {
            tex.colorSpace = THREE.SRGBColorSpace;
            tex.anisotropy = 8;
            tex.generateMipmaps = true;
            tex.minFilter = THREE.LinearMipmapLinearFilter;
            ok(tex);
        }, undefined, () => bad(new Error("missing " + path)))));
    }
    return cache.get(path);
}
export function data(path) {     // 깊이 · 마스크처럼 색 변환 없이 읽는 그림
    return image(path).then((t) => { const c = t.clone(); c.colorSpace = THREE.NoColorSpace; c.needsUpdate = true; return c; });
}
function canvasTex(size, draw, srgb = true) {
    const c = document.createElement("canvas");
    c.width = c.height = size;
    draw(c.getContext("2d"), size);
    const tex = new THREE.CanvasTexture(c);
    tex.colorSpace = srgb ? THREE.SRGBColorSpace : THREE.NoColorSpace;
    return tex;
}
export const SPRITES = {};
export function makeSprites() {
    const radial = (stops) => (g, s) => {
        const grad = g.createRadialGradient(s / 2, s / 2, 0, s / 2, s / 2, s / 2);
        for (const [k, c] of stops) grad.addColorStop(k, c);
        g.fillStyle = grad;
        g.fillRect(0, 0, s, s);
    };
    SPRITES.soft = canvasTex(64, radial([[0, "rgba(255,255,255,1)"], [0.35, "rgba(255,255,255,0.55)"], [1, "rgba(255,255,255,0)"]]), false);
    SPRITES.spark = canvasTex(64, radial([[0, "rgba(255,255,255,1)"], [0.12, "rgba(255,255,255,0.9)"], [0.3, "rgba(255,255,255,0.2)"], [1, "rgba(255,255,255,0)"]]), false);
    SPRITES.streak = canvasTex(64, (g, s) => {      // 가로로 긴 줄 (속도 방향으로 늘린다)
        const grad = g.createLinearGradient(0, 0, s, 0);
        grad.addColorStop(0, "rgba(255,255,255,0)");
        grad.addColorStop(0.7, "rgba(255,255,255,0.8)");
        grad.addColorStop(1, "rgba(255,255,255,0)");
        g.fillStyle = grad;
        const v = g.createLinearGradient(0, 0, 0, s);
        g.fillRect(0, s * 0.4, s, s * 0.2);
        void v;
    }, false);
    SPRITES.ink = canvasTex(64, (g, s) => {         // 각진 먹 조각
        const r = rng(7);
        g.fillStyle = "#fff";
        g.beginPath();
        for (let i = 0; i < 7; i++) {
            const a = (i / 7) * Math.PI * 2, d = s * (0.25 + r() * 0.22);
            g[i ? "lineTo" : "moveTo"](s / 2 + Math.cos(a) * d, s / 2 + Math.sin(a) * d);
        }
        g.fill();
    }, false);
    SPRITES.coin = canvasTex(64, (g, s) => {
        g.fillStyle = "#c98f1c";
        g.beginPath(); g.ellipse(s / 2, s / 2, s * 0.44, s * 0.44, 0, 0, Math.PI * 2); g.fill();
        g.fillStyle = "#ffd75e";
        g.beginPath(); g.ellipse(s / 2, s / 2, s * 0.34, s * 0.34, 0, 0, Math.PI * 2); g.fill();
        g.strokeStyle = "#a06a10"; g.lineWidth = 3;
        g.beginPath(); g.ellipse(s / 2, s / 2, s * 0.22, s * 0.22, 0, 0, Math.PI * 2); g.stroke();
    });
    SPRITES.drop = canvasTex(64, (g, s) => {
        g.fillStyle = "#fff";
        g.beginPath(); g.ellipse(s / 2, s / 2, s * 0.08, s * 0.45, 0, 0, Math.PI * 2); g.fill();
    }, false);
    SPRITES.ring = canvasTex(128, (g, s) => {
        g.strokeStyle = "#fff"; g.lineWidth = s * 0.06;
        g.beginPath(); g.arc(s / 2, s / 2, s * 0.42, 0, Math.PI * 2); g.stroke();
    }, false);
    return SPRITES;
}
export { canvasTex };

// ── 그림 공간 카메라: 그림(정규화 x, y)의 어디를 zoom 배로 보는지 → 원근 카메라 위치 ─────────
// 그림 평면은 z = 0, 화면을 덮는 크기(cover). parallax 층(파티클 · 소품)은 0 < z < 카메라.
export function planeSize(aspect) {
    return aspect >= W / H ? { w: VIEW_H * aspect, h: VIEW_H } : { w: VIEW_W, h: VIEW_W / aspect };
}
export function placeCamera(camera, size, view, shake = [0, 0]) {
    const zoom = Math.max(1, view.zoom);
    const halfW = VIEW_W / 2 / zoom, halfH = VIEW_H / 2 / zoom;
    const x = clamp((view.x - 0.5) * size.w, -size.w / 2 + halfW, size.w / 2 - halfW);
    const y = clamp((0.5 - view.y) * size.h, -size.h / 2 + halfH, size.h / 2 - halfH);
    camera.position.set(x + shake[0], y + shake[1], D0 / zoom);
    camera.rotation.set(0, 0, view.roll || 0);
    camera.updateMatrixWorld();
}
// 그림 정규화 좌표 → 평면 위 월드 좌표
export const at = (size, u, v, z = 0) => new THREE.Vector3((u - 0.5) * size.w, (0.5 - v) * size.h, z);
