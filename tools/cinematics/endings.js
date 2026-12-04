// tools/cinematics/endings.js
// 엔딩 필름 5종 — 엔딩마다 한 비트: 행동 14초(카메라 이동 + 빛 · 입자) → 루프 6초. 제목 · 에필로그 글은 게임(EndingState)이 위에 찍는다.
import * as THREE from "three";
import { image, at, placeCamera, keys, pnoise, osc, ramp, smooth, SPRITES } from "./kit.js";
import { paint, sprite, particles, periodic } from "./layers.js";
import { fog, shaft, sway } from "./scenes.js";

const L = 6, LENGTH = 14;
const flick = (ctx, seed, depth = 0.3, cycles = 18) => 1 - depth / 2 + depth * pnoise(ctx.t, L, cycles, seed);
function view(camera, size, list, ctx, amp = 0.003) {
    const v = keys(list, ctx.p);
    const [sx, sy] = sway(ctx, amp);
    v.x += sx; v.y += sy;
    placeCamera(camera, size, v);
}
const motes = (S, o) => particles({ count: o.count || 100, seed: o.seed || 1, texture: o.texture || "soft", blend: "add", life: periodic(o.life || 6, L),
    center: at(S, o.u, o.v, o.z ?? 0.8).toArray(), box: o.box, vel: o.vel || [0.03, 0.02, 0], spread: o.spread || [0.03, 0.03, 0],
    accel: o.accel, turb: o.turb ?? 0.05, turbFreq: (2 * Math.PI * 2) / L, size: o.size || 0.025, color: o.color, color2: o.color2,
    opacity: o.opacity ?? 0.6, fadeIn: 0.3, fadeOut: 0.3, twinkle: o.twinkle ?? 0.4, spin: o.spin, align: o.align, stretch: o.stretch });

async function relocation({ camera }) {
    const scene = new THREE.Scene();
    const art = paint(await image("assets/endings/ending_relocate.png"));
    const S = art.size;
    scene.add(art.mesh);
    art.glow("warm", 0.4, 0.7, 0.12, [1, 0.7, 0.4], 0.15);
    const rays = shaft({ w: S.w * 0.5, h: S.h * 1.1, x: at(S, 0.78, 0.55).x, y: at(S, 0.78, 0.55).y, angle: -1.15, alpha: 0.16, color: [1, 0.75, 0.45] });
    const pollen = motes(S, { u: 0.55, v: 0.5, box: [S.w * 0.45, S.h * 0.4, 0.6], count: 140, size: 0.02, color: [1, 0.85, 0.55], seed: 3 });
    const near = motes(S, { u: 0.5, v: 0.6, z: 2, box: [S.w * 0.4, S.h * 0.35, 0.3], count: 24, size: 0.04, color: [1, 0.8, 0.5], seed: 4, opacity: 0.3 });
    for (const o of [rays, pollen, near]) scene.add(o.mesh);
    const CAM = [{ t: 0, x: 0.3, y: 0.42, zoom: 1.22 }, { t: LENGTH, x: 0.6, y: 0.46, zoom: 1.04 }];
    return {
        scene, update(ctx) {
            view(camera, S, CAM, ctx);
            art.set(ctx.t);
            art.light(0, 0.92, 0.43, 0.06, [1, 0.8, 0.5], 0.55 + 0.1 * osc(ctx.t, L, 1));
            art.light(1, 0.58, 0.67, 0.025, [1, 0.6, 0.25], 0.9 * flick(ctx, 2));
            art.light(2, 0.73, 0.67, 0.025, [1, 0.6, 0.25], 0.9 * flick(ctx, 3));
            art.light(3, 0.35, 0.33, 0.05, [1, 0.8, 0.5], 0.3);
            rays.u.uTime.value = ctx.t;
            pollen.set(ctx.t); near.set(ctx.t);
            return { lift: [0.01, 0.005, 0], gain: [1.03, 0.98, 0.9], sat: 1.04, bloom: 0.5, threshold: 0.72 };
        },
    };
}

async function monopoly({ camera }) {
    const scene = new THREE.Scene();
    const art = paint(await image("assets/endings/ending_monopoly.png"));
    const S = art.size;
    scene.add(art.mesh);
    art.glow("gold", 0.32, 0.62, 0.22, [1, 0.8, 0.35], 0.6);
    const coins = particles({ count: 70, seed: 11, texture: "coin", blend: "normal", life: periodic(2, L), center: at(S, 0.62, -0.05, 1.2).toArray(),
        box: [S.w * 0.4, 0.05, 0.6], vel: [0, -2.4, 0], spread: [0.15, 0.4, 0], accel: [0, -1.2, 0], size: 0.07, sizeJitter: 0.4,
        spin: 8, color: [1, 1, 1], opacity: 1, fadeIn: 0.02, fadeOut: 0.08, depthTest: false });
    const glints = motes(S, { u: 0.8, v: 0.82, z: 0.2, box: [S.w * 0.18, S.h * 0.12, 0.05], count: 90, texture: "spark", size: 0.03,
        color: [1, 0.9, 0.55], seed: 12, life: 1, twinkle: 0.9, opacity: 1, vel: [0, 0, 0] });
    const purple = motes(S, { u: 0.6, v: 0.18, z: 0.3, box: [S.w * 0.08, S.h * 0.1, 0.1], count: 60, color: [0.8, 0.4, 1], seed: 13, size: 0.04,
        vel: [0, -0.05, 0.1] });
    for (const o of [purple, glints, coins]) scene.add(o.mesh);
    const CAM = [{ t: 0, x: 0.3, y: 0.4, zoom: 1.22 }, { t: LENGTH, x: 0.62, y: 0.46, zoom: 1.04 }];
    return {
        scene, update(ctx) {
            view(camera, S, CAM, ctx);
            art.set(ctx.t);
            art.swirl(0.6, 0.13, 0.11, 0.13, ctx.t * 1.4, 0.35, [0.8, 0.35, 1]);
            art.light(0, 0.6, 0.15, 0.12, [0.75, 0.35, 1], 0.35 * flick(ctx, 5, 0.3));
            art.light(1, 0.04, 0.22, 0.03, [1, 0.6, 0.25], 0.9 * flick(ctx, 6));
            art.light(2, 0.82, 0.85, 0.15, [1, 0.8, 0.35], 0.18 + 0.08 * osc(ctx.t, L, 2));
            coins.set(ctx.t); glints.set(ctx.t); purple.set(ctx.t);
            return { lift: [0.01, 0.005, 0], gain: [1.03, 0.99, 0.9], sat: 1.04, bloom: 0.55, threshold: 0.7 };
        },
    };
}

async function abyss({ camera }) {
    const scene = new THREE.Scene();
    const art = paint(await image("assets/endings/ending_abyss.png"));
    const S = art.size;
    scene.add(art.mesh);
    art.glow("purple", 0.1, 0.3, 0.35, [0.85, 0.35, 1], 0.5);
    const low = fog({ w: S.w * 1.4, h: S.h * 0.5, y: at(S, 0.5, 0.85).y, z: 0.4, color: [0.25, 0.08, 0.3], alpha: 0.55, scale: 3, density: 0.42,
        speed: [-0.04, 0], band: [0, 0.75] });
    const red = motes(S, { u: 0.7, v: 0.55, z: 0.4, box: [S.w * 0.25, S.h * 0.3, 0.3], count: 90, color: [1, 0.2, 0.25], color2: [0.6, 0.1, 0.6],
        seed: 21, size: 0.035, vel: [-0.05, 0.08, 0], turb: 0.12 });
    const pull = particles({ count: 80, seed: 22, texture: "soft", blend: "add", life: periodic(2, L), center: at(S, 0.45, 0.6, 0.4).toArray(),
        box: [S.w * 0.2, S.h * 0.25, 0.1], vel: [0.55, -0.05, 0], spread: [0.1, 0.1, 0], size: 0.04, color: [0.6, 0.2, 0.9], opacity: 0.5 });
    for (const o of [low, red, pull]) scene.add(o.mesh);
    const CAM = [{ t: 0, x: 0.36, y: 0.46, zoom: 1.22 }, { t: LENGTH, x: 0.64, y: 0.46, zoom: 1.06 }];
    return {
        scene, update(ctx) {
            view(camera, S, CAM, ctx);
            art.set(ctx.t);
            art.swirl(0.73, 0.47, 0.07, 0.22, ctx.t * 1.3, 0.5, [0.6, 0.15, 0.85]);
            art.light(0, 0.56, 0.47, 0.035, [1, 0.3, 0.9], 1.0 * flick(ctx, 23, 0.5));
            art.light(1, 0.93, 0.45, 0.035, [1, 0.3, 0.9], 1.0 * flick(ctx, 24, 0.5));
            art.light(2, 0.08, 0.12, 0.06, [0.8, 0.85, 1], 0.3);
            art.light(3, 0.45, 0.55, 0.15, [0.9, 0.1, 0.2], 0.12 + 0.12 * (0.5 + 0.5 * osc(ctx.t, L, 2)));
            low.u.uTime.value = ctx.t;
            red.set(ctx.t); pull.set(ctx.t);
            return { lift: [0.01, 0, 0.025], gain: [0.95, 0.85, 1.05], sat: 1.0, bloom: 0.8, threshold: 0.45, vignette: 0.75 };
        },
    };
}

async function trueDawn({ camera }) {
    const scene = new THREE.Scene();
    const art = paint(await image("assets/endings/ending_true.png"));
    const S = art.size;
    scene.add(art.mesh);
    const sun = at(S, 0.15, 0.55);
    const rays = shaft({ w: S.w * 0.55, h: S.h * 0.9, x: sun.x + S.w * 0.22, y: sun.y + 0.1, angle: 1.35, alpha: 0.1, color: [1, 0.8, 0.5] });
    const mist = fog({ w: S.w * 1.3, h: S.h * 0.45, y: at(S, 0.4, 0.78).y, z: 0.35, color: [1, 0.85, 0.7], alpha: 0.28, scale: 2.6, density: 0.45,
        speed: [0.03, 0], band: [0, 0.8] });
    const gold = motes(S, { u: 0.45, v: 0.5, box: [S.w * 0.45, S.h * 0.4, 0.6], count: 150, size: 0.02, color: [1, 0.85, 0.55], seed: 31 });
    const rune = motes(S, { u: 0.88, v: 0.48, z: 0.2, box: [S.w * 0.08, S.h * 0.12, 0.05], count: 40, size: 0.025, color: [0.7, 0.85, 1],
        seed: 32, vel: [0, 0.08, 0], twinkle: 0.7 });
    for (const o of [rays, mist, gold, rune]) scene.add(o.mesh);
    const CAM = [{ t: 0, x: 0.5, y: 0.42, zoom: 1.18 }, { t: LENGTH, x: 0.42, y: 0.52, zoom: 1.02 }];
    return {
        scene, update(ctx) {
            view(camera, S, CAM, ctx);
            const rise = smooth(ramp(ctx.p, 0, 10));
            art.set(ctx.t, { exposure: 0.88 + 0.14 * rise });
            art.light(0, 0.15, 0.55, 0.06, [1, 0.82, 0.5], 0.45 + 0.25 * rise + 0.06 * osc(ctx.t, L, 1));
            art.light(1, 0.85, 0.42, 0.03, [0.6, 0.8, 1], 0.6 * flick(ctx, 33, 0.4));
            art.light(2, 0.92, 0.5, 0.03, [0.6, 0.8, 1], 0.6 * flick(ctx, 34, 0.4));
            rays.u.uTime.value = ctx.t; mist.u.uTime.value = ctx.t;
            gold.set(ctx.t); rune.set(ctx.t);
            return { lift: [0.005, 0.004, 0.002], gain: [1.02, 0.98, 0.92], sat: 1.05, bloom: 0.45, threshold: 0.75 };
        },
    };
}

async function newGatekeeper({ camera }) {
    const scene = new THREE.Scene();
    const art = paint(await image("assets/backgrounds/portal_arena.png"));
    const S = art.size;
    scene.add(art.mesh);
    art.glow("purple", 0.04, 0.22, 0.6, [0.8, 0.35, 1], 0.4);
    const hero = sprite(await image("assets/sprites/protagonist_idle.png"), S.h * 0.42, { order: 5 });
    hero.mesh.scale.x = -1;                         // 포탈(왼쪽)을 본다
    const feet = at(S, 0.36, 0.78, 0.15);
    hero.mesh.position.copy(feet);
    const shadow = new THREE.Mesh(new THREE.PlaneGeometry(1, 1), new THREE.MeshBasicMaterial({ map: SPRITES.soft, color: 0x000000,
        transparent: true, opacity: 0.6, depthWrite: false }));
    shadow.position.set(feet.x - 0.55, feet.y + 0.02, 0.1);
    shadow.scale.set(3.0, 0.3, 1);
    shadow.renderOrder = 4;
    const pull = particles({ count: 110, seed: 42, texture: "soft", blend: "add", life: periodic(2, L), center: [feet.x, feet.y + S.h * 0.15, 0.3],
        box: [0.12, S.h * 0.15, 0.05], vel: [-(feet.x - at(S, 0.04, 0.25).x) / 2, (at(S, 0.04, 0.25).y - feet.y - S.h * 0.15) / 2, 0],
        spread: [0.1, 0.1, 0], turb: 0.06, turbFreq: 5, size: 0.04, color: [0.7, 0.3, 1], color2: [0.35, 0.1, 0.7], opacity: 0.55 });
    const low = fog({ w: S.w * 1.4, h: S.h * 0.5, y: at(S, 0.5, 0.75).y, z: 0.3, color: [0.3, 0.12, 0.42], alpha: 0.5, scale: 3, density: 0.42,
        speed: [-0.05, 0], band: [0, 0.75] });
    const motesFar = motes(S, { u: 0.5, v: 0.3, box: [S.w * 0.5, S.h * 0.25, 0.4], count: 80, color: [0.8, 0.5, 1], seed: 43, size: 0.025 });
    scene.add(shadow);
    for (const o of [hero, low, pull, motesFar]) scene.add(o.mesh);
    const CAM = [{ t: 0, x: 0.36, y: 0.58, zoom: 1.7 }, { t: LENGTH, x: 0.24, y: 0.44, zoom: 1.12 }];
    return {
        scene, update(ctx) {
            view(camera, S, CAM, ctx);
            hero.mesh.position.y = feet.y + 0.01 * osc(ctx.t, L, 1);
            hero.u.uTint.value.set(0.85, 0.8, 1.0);
            art.set(ctx.t);
            art.swirl(0.035, 0.24, 0.035, 0.12, ctx.t * 1.6, 1.0, [0.7, 0.25, 1]);
            art.light(0, 0.04, 0.25, 0.08, [0.7, 0.3, 1], 0.9 * flick(ctx, 44, 0.3));
            art.light(1, 0.13, 0.27, 0.025, [1, 0.3, 0.9], 0.9 * flick(ctx, 45, 0.5));
            art.light(2, 0.6, 0.06, 0.05, [0.8, 0.85, 1], 0.3);
            art.light(3, 0.36, 0.62, 0.1, [0.6, 0.25, 1], 0.35 + 0.15 * osc(ctx.t, L, 2));
            pull.set(ctx.t); low.u.uTime.value = ctx.t; motesFar.set(ctx.t);
            return { lift: [0.01, 0.005, 0.03], gain: [0.92, 0.88, 1.06], sat: 0.95, bloom: 0.75, threshold: 0.48, vignette: 0.7 };
        },
    };
}

const film = (ending, make, music, preload) => ({
    id: ending, ending, group: "endings", dir: "assets/video/endings", loop: L,
    stages: [{ id: ending, start: 0, music }], beats: [{ start: 0, hold: LENGTH, text: 0 }], cues: [],
    shots: [{ from: 0, to: 999, make }], preload: preload.map((p) => () => image(p)),
});
export const ENDINGS = [
    film("relocation", relocation, "ending_bright", ["assets/endings/ending_relocate.png"]),
    film("monopoly", monopoly, "ending_bright", ["assets/endings/ending_monopoly.png"]),
    film("abyss", abyss, "ending_dark", ["assets/endings/ending_abyss.png"]),
    film("true_dawn", trueDawn, "ending_bright", ["assets/endings/ending_true.png"]),
    film("new_gatekeeper", newGatekeeper, "ending_dark", ["assets/backgrounds/portal_arena.png", "assets/sprites/protagonist_idle.png"]),
];
