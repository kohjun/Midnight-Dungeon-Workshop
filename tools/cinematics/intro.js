// tools/cinematics/intro.js
// 인트로 필름 — 7장면 · 14비트. 비트마다 행동(start → hold) + 루프(hold 에서 멈춘 장면, L 초). 문구는 게임이 위에 찍는다
// (로케일 intro.lines — 영상에는 글자가 없다). 효과음은 cues · loopCues 로 게임이 Audio.play 한다.
//   peace    0      cut1 공방 — 촛불 · 창빛 · 먼지
//   storm    12.6   타이틀 밤 외경(깊이 맵 2.5D) — 비 · 구름 · 벼락 · 포탈 소용돌이 → 길드 결계 돔
//   defense  25.6   밤 돌길 — 스승과 떠 있는 화염 검 · 번개 오브가 포탈에서 오는 마물을 막는다 (주기 6초 전투)
//   vanish   38.6   빈 공방(차가운 빛) — 식어 가는 벽난로
//   contract 51.6   책상 위 양피지가 펼쳐지고 글이 쓰이고 밀랍 인장이 찍힌다
//   circuit  64.6   공명 회로 — 진열장 도선이 가운데에서 점화, 마력이 망치로
//   vow      77.6   용광로 불꽃 → 밤 외경으로 물러나며 로고 (로고는 게임이 그린다)
import * as THREE from "three";
import { image, data, at, placeCamera, keys, pnoise, osc, ramp, smooth, clamp, lerp, rng, W } from "./kit.js";
import { paint, sprite, particles, periodic, bolt } from "./layers.js";
import { fog, shaft, dome, crescentTex, parchmentTex, scriptTex, sealTex, woodTex, shakeAt, flashAt, sway } from "./scenes.js";
import { SPRITES } from "./kit.js";

const L = 6;
const CUTS = [12, 25, 38, 51, 64, 77, 84];            // 장면이 바뀌는 비트의 시작 (0.6초 암전 → 새 장면)
const SW = (c) => c + 0.6;

// ── 공용 ─────────────────────────────────────────────────────
const P = {
    cut1: "assets/intro/cut1.png", title: "assets/backgrounds/title.png", depth: "assets/title_fx/depth.png",
    lane: "assets/backgrounds/night_lane.png", day: "assets/backgrounds/day_workshop.png", circuit: "assets/backgrounds/intro_circuit.png",
};
const sp = (name) => `assets/sprites/${name}.png`;

function motes(size, o) {
    return particles({ count: o.count || 120, seed: o.seed || 3, texture: "soft", blend: "add", life: periodic(o.life || 6, L),
        center: at(size, o.u, o.v, o.z ?? 0.8).toArray(), box: o.box, vel: o.vel || [0.02, 0.03, 0], spread: o.spread || [0.03, 0.03, 0],
        turb: o.turb ?? 0.05, turbFreq: 2 * Math.PI / L * 2, size: o.size || 0.025, color: o.color || [1, 0.85, 0.6],
        opacity: o.opacity ?? 0.6, fadeIn: 0.3, fadeOut: 0.3, twinkle: o.twinkle ?? 0.4 });
}
function embers(size, u, v, o = {}) {
    return particles({ count: o.count || 24, seed: o.seed || 9, texture: "spark", blend: "add", life: periodic(o.life || 1.5, L),
        center: at(size, u, v, o.z ?? 0.3).toArray(), box: o.box || [0.02, 0.01, 0.02], vel: o.vel || [0, 0.35, 0],
        spread: o.spread || [0.06, 0.12, 0.02], accel: o.accel || [0.02, 0.05, 0], turb: 0.02, turbFreq: 6, size: o.size || 0.018,
        color: o.color || [1, 0.6, 0.2], color2: o.color2 || [0.9, 0.2, 0.05], opacity: o.opacity ?? 1, fadeOut: 0.6 });
}
const flick = (ctx, seed, depth = 0.3, cycles = 18) => 1 - depth / 2 + depth * pnoise(ctx.t, L, cycles, seed);
function view(camera, size, list, ctx, shake = [0, 0], amp = 0.004) {
    const v = keys(list, ctx.p);
    const [sx, sy] = sway(ctx, amp);
    v.x += sx; v.y += sy;
    placeCamera(camera, size, v, shake);
}

// ── 1 peace ──────────────────────────────────────────────────
async function peace({ camera }) {
    const scene = new THREE.Scene();
    const art = paint(await image(P.cut1));
    const S = art.size;
    scene.add(art.mesh);
    art.glow("warm", 0.3, 0.62, 0.3, [1, 0.62, 0.3], 0.25);
    const beam = shaft({ w: S.w * 0.22, h: S.h * 0.75, x: at(S, 0.74, 0.5).x, y: at(S, 0.74, 0.5).y, angle: -0.32, alpha: 0.22 });
    const dust = motes(S, { u: 0.72, v: 0.45, box: [S.w * 0.12, S.h * 0.3, 0.6], count: 150, size: 0.018 });
    const near = motes(S, { u: 0.5, v: 0.5, z: 2.2, box: [S.w * 0.4, S.h * 0.35, 0.4], count: 30, size: 0.03, seed: 8, opacity: 0.35 });
    const fires = [embers(S, 0.05, 0.6, { seed: 2 }), embers(S, 0.515, 0.36, { seed: 4, count: 14 }), embers(S, 0.57, 0.36, { seed: 5, count: 14 })];
    for (const o of [beam, dust, near, ...fires]) scene.add(o.mesh);
    const CAM = [{ t: 0, x: 0.27, y: 0.34, zoom: 1.7 }, { t: 5, x: 0.33, y: 0.42, zoom: 1.42 }, { t: 12, x: 0.66, y: 0.37, zoom: 1.3 }];
    return {
        scene, update(ctx) {
            view(camera, S, CAM, ctx);
            art.set(ctx.t);
            art.light(0, 0.05, 0.62, 0.05, [1, 0.6, 0.25], 0.9 * flick(ctx, 1));
            art.light(1, 0.54, 0.36, 0.07, [1, 0.65, 0.3], 0.75 * flick(ctx, 2));
            art.light(2, 0.8, 0.22, 0.16, [1, 0.92, 0.75], 0.3);
            beam.u.uTime.value = ctx.t;
            for (const o of [dust, near, ...fires]) o.set(ctx.t);
            return { lift: [0.012, 0.006, 0], gain: [1.06, 0.99, 0.9], sat: 1.05, bloom: 0.6, threshold: 0.62 };
        },
    };
}

// ── 2 storm ──────────────────────────────────────────────────
const PORTAL = { u: 0.855, v: 0.6 };
const STRIKES = [{ t: 13.1, amp: 0.8, decay: 5 }, { t: 14.2, amp: 1, decay: 5 }, { t: 21.8, amp: 0.65 }];
async function storm({ camera }) {
    const scene = new THREE.Scene();
    const art = paint(await image(P.title), { depth: await data(P.depth), depthScale: 1.1 });
    const S = art.size;
    scene.add(art.mesh);
    art.glow("warm", 0.32, 0.62, 0.55, [1, 0.6, 0.25], 0.35);
    const clouds = fog({ w: S.w * 1.4, h: S.h * 0.7, y: at(S, 0.5, 0.2).y, z: 0.25, color: [0.08, 0.08, 0.13], alpha: 0.85, scale: 2.2,
        density: 0.35, speed: [0.035, 0.004], band: [0.0, 1.0] });
    const ground = fog({ w: S.w * 1.4, h: S.h * 0.5, y: at(S, 0.5, 0.85).y, z: 0.45, color: [0.32, 0.27, 0.42], alpha: 0.5, scale: 3,
        density: 0.45, speed: [0.05, 0], band: [0, 0.75] });
    const rain = particles({ count: 900, seed: 21, texture: "streak", blend: "add", align: true, stretch: 0.22, life: periodic(0.75, L),
        center: [camera.position.x, 0, 1.6], box: [S.w * 0.75, S.h * 0.9, 1.2], vel: [-0.9, -7.5, 0], spread: [0.1, 0.8, 0],
        size: 0.022, color: [0.62, 0.68, 0.9], opacity: 0.32, fadeIn: 0.05, fadeOut: 0.1 });
    const pour = particles({ count: 110, seed: 31, texture: "soft", blend: "add", life: periodic(3, L),
        center: at(S, PORTAL.u, 0.66, 0.35).toArray(), box: [0.12, 0.25, 0.05], vel: [-0.18, 0.12, 0.25], spread: [0.12, 0.1, 0.1],
        turb: 0.06, turbFreq: 2.1, size: 0.035, color: [0.85, 0.4, 1], color2: [0.4, 0.15, 0.9], opacity: 0.9, rate: 0, twinkle: 0.3 });
    const D = dome({ w: S.w * 0.24, h: S.h * 0.95, x: at(S, PORTAL.u, 0.8).x, y: at(S, PORTAL.u, 0.8).y, z: 0.3, color: [1, 0.78, 0.38] });
    const sky = [bolt(303, at(S, 0.3, -0.05).toArray(), at(S, 0.22, 0.6).toArray(), { width: 0.05, branches: 3, color: [0.75, 0.7, 1] }),
        bolt(101, at(S, 0.79, -0.05).toArray(), at(S, 0.86, 0.41).toArray(), { width: 0.06, branches: 4 }),
        bolt(202, at(S, 0.66, -0.05).toArray(), at(S, PORTAL.u, 0.38).toArray(), { width: 0.045, branches: 3, color: [0.9, 0.75, 1] })];
    for (const o of [clouds, ground, D, pour, rain]) scene.add(o.mesh);
    for (const b of sky) scene.add(b.group);
    const CAM = [{ t: 12.6, x: 0.55, y: 0.46, zoom: 1.12 }, { t: 19.5, x: 0.77, y: 0.5, zoom: 1.6 }, { t: 25, x: 0.7, y: 0.48, zoom: 1.28 }];
    return {
        scene, update(ctx) {
            view(camera, S, CAM, ctx, shakeAt(ctx, STRIKES), 0.003);
            rain.u.uCenter.value.x = camera.position.x;
            rain.u.uCenter.value.y = camera.position.y;
            const open = smooth(ramp(ctx.p, 14.3, 17));
            art.set(ctx.t);
            art.swirl(PORTAL.u, 0.6, 0.048, 0.16, ctx.t * (0.8 + open * 1.6), 0.15 + open * 0.55, [0.75, 0.3, 1]);
            art.light(0, 0.75, 0.57, 0.03, [1, 0.3, 0.9], 0.9 * flick(ctx, 3, 0.4));
            art.light(1, 0.975, 0.57, 0.03, [1, 0.3, 0.9], 0.9 * flick(ctx, 4, 0.4));
            art.light(2, PORTAL.u, 0.62, 0.1, [0.7, 0.3, 1], 0.25 + open * 0.55);
            art.light(3, 0.6, 0.43, 0.025, [1, 0.6, 0.25], 0.8 * flick(ctx, 5));
            art.light(4, 0.5, 0.65, 0.025, [1, 0.6, 0.25], 0.8 * flick(ctx, 6));
            art.light(5, 0.735, 0.1, 0.06, [0.75, 0.82, 1], 0.25);
            clouds.u.uTime.value = ctx.t; ground.u.uTime.value = ctx.t;
            rain.set(ctx.t);
            pour.set(ctx.t, open);
            const grow = smooth(ramp(ctx.p, 19.8, 21.4));
            D.u.uTime.value = ctx.t; D.u.uGrow.value = grow; D.u.uAlpha.value = grow > 0 ? 0.9 : 0;
            D.u.uRipple.value = !ctx.loop && ctx.t >= 21.85 ? ctx.t - 21.85 : -1;
            STRIKES.forEach((s, i) => {
                const dt = ctx.t - s.t;
                sky[i].u.uAlpha.value = ctx.loop || dt < 0 || dt > 0.45 ? 0 : (dt < 0.08 || (dt > 0.16 && dt < 0.3) ? 1 : 0.25) * (1 - dt / 0.45);
            });
            const flash = flashAt(ctx, STRIKES);
            return { lift: [0.01, 0.01, 0.03], gain: [0.86, 0.9, 1.08], sat: 0.92, exposure: 0.95 + flash * 0.25, bloom: 0.75,
                threshold: 0.5, flash: flash * 0.22, flashColor: [0.85, 0.75, 1], aberr: flash * 0.008 };
        },
    };
}

// ── 3 defense: 주기 6초 전투 ────────────────────────────────
const WAVE = [
    { kind: "goblin", at: 0.0, life: 3.1, by: "sword", set: 0 }, { kind: "slime", at: 1.0, life: 3.4, by: "orb", set: 0 },
    { kind: "goblin", at: 2.1, life: 2.9, by: "sword", set: 0 }, { kind: "skeleton", at: 3.0, life: 3.2, by: "orb", set: 0 },
    { kind: "slime", at: 4.1, life: 3.0, by: "sword", set: 0 }, { kind: "goblin", at: 5.0, life: 3.3, by: "orb", set: 0 },
    { kind: "ogre", at: 0.6, life: 3.8, by: "both", set: 1 }, { kind: "skeleton", at: 3.6, life: 3.1, by: "sword", set: 1 },
];
const MON = { goblin: { h: 0.21, flip: true, v: 0.085 }, slime: { h: 0.13, flip: false, v: 0.06 }, skeleton: { h: 0.24, flip: true, v: 0.07 },
    ogre: { h: 0.3, flip: true, v: 0.055 } };
const KILL = { goblin: "kill_goblin", slime: "kill_slime", skeleton: "kill_skeleton", ogre: "kill_ogre" };
const START_U = 0.86, GROUND_V = 0.8, SET2_FROM = 32.5;
const SWORD = { u: 0.38, v: 0.6 }, ORB = { u: 0.3, v: 0.555 };
// 그 시각에 살아 있는(또는 막 죽은) 회차: 시작 시각 s = 6k + at
function cycleOf(e, t) {
    const k = Math.floor((t - e.at) / L);
    return { s: k * L + e.at, age: t - (k * L + e.at) };
}
export function battleEvents(t0, t1, withSet2) {        // [t0, t1) 의 발사 · 처치 사건 (효과음 큐)
    const out = [];
    for (const e of WAVE) {
        if (e.set === 1 && !withSet2) continue;
        for (let k = Math.floor((t0 - e.at) / L) - 1; k * L + e.at < t1; k++) {
            const s = k * L + e.at, kill = s + e.life;
            if (e.by !== "orb" && kill - 0.5 >= t0 && kill - 0.5 < t1) out.push({ t: kill - 0.5, sound: "shoot_blade" });
            if (e.by !== "sword" && kill - 0.05 >= t0 && kill - 0.05 < t1) out.push({ t: kill - 0.05, sound: "shoot_spell" });
            if (kill >= t0 && kill < t1) out.push({ t: kill, sound: KILL[e.kind] });
        }
    }
    return out.sort((a, b) => a.t - b.t);
}
async function defense({ camera }) {
    const scene = new THREE.Scene();
    const art = paint(await image(P.lane));
    const S = art.size;
    scene.add(art.mesh);
    const place = (obj, u, v, z) => obj.mesh.position.copy(at(S, u, v, z));
    const shop = sprite(await image(sp("building_workshop")), S.h * 0.5, { order: 2 });
    const gate = sprite(await image(sp("building_portal")), S.h * 0.5, { order: 2 });
    place(shop, 0.06, 0.83, 0.02); place(gate, 0.92, 0.83, 0.02);
    const master = sprite(await image(sp("shopkeeper")), S.h * 0.66, { order: 7 });
    place(master, 0.22, 1.08, 0.9);
    const sword = sprite(await image(sp("flame_sword")), S.h * 0.11, { order: 6 });
    const orb = sprite(await image(sp("lightning_orb")), S.h * 0.085, { order: 6 });
    const vortex = particles({ count: 90, seed: 41, texture: "soft", blend: "add", life: periodic(1.5, L), ellipse: true,
        center: at(S, 0.92, 0.7, 0.05).toArray(), box: [0.17, 0.3, 0.01], vel: [0, 0, 0], spread: [0.05, 0.05, 0], turb: 0.05, turbFreq: 4,
        size: 0.06, color: [0.8, 0.35, 1], color2: [0.3, 0.1, 0.7], opacity: 0.55, twinkle: 0.4 });
    const aura = [embers(S, SWORD.u, SWORD.v, { seed: 6, count: 30, z: 0.65, box: [0.12, 0.05, 0.02], vel: [0, 0.2, 0] }),
        particles({ count: 40, seed: 7, texture: "spark", blend: "add", life: periodic(0.75, L), center: at(S, ORB.u, ORB.v - 0.02, 0.65).toArray(),
            box: [0.05, 0.05, 0.01], radial: 0.5, size: 0.02, color: [0.8, 0.7, 1], opacity: 0.9, fadeOut: 0.5 })];
    const motesNear = motes(S, { u: 0.5, v: 0.6, z: 1.4, box: [S.w * 0.4, S.h * 0.3, 0.3], count: 40, color: [0.7, 0.6, 1], opacity: 0.3, seed: 12 });
    const crescent = crescentTex();
    const mons = [];
    for (const [i, e] of WAVE.entries()) {
        const spec = MON[e.kind];
        const m = sprite(await image(sp(e.kind)), S.h * spec.h, { order: 4, seed: i * 3.1 });
        if (spec.flip) m.mesh.scale.x = -1;
        const slash = new THREE.Mesh(new THREE.PlaneGeometry(0.5, 0.5), new THREE.MeshBasicMaterial({ map: crescent, transparent: true,
            blending: THREE.AdditiveBlending, depthWrite: false, depthTest: false, color: new THREE.Color(1, 0.55, 0.15) }));
        slash.renderOrder = 7;
        const kill = at(S, START_U - spec.v * e.life, GROUND_V - 0.05);
        const zap = bolt(500 + i, at(S, ORB.u, ORB.v - 0.04).toArray(), [kill.x, kill.y + 0.25], { width: 0.03, branches: 2, depth: 5, rough: 0.5 });
        const ink = particles({ count: 40, seed: 70 + i, texture: "ink", blend: "normal", oneShot: true, life: 0.9, center: [kill.x, kill.y + 0.2, 0.1],
            box: [0.08, 0.1, 0], radial: 1.2, accel: [0, -1.5, 0], size: 0.07, color: [0.05, 0.03, 0.06], opacity: 1, fadeIn: 0.01, fadeOut: 0.5, spin: 6 });
        const glow = particles({ count: 26, seed: 90 + i, texture: "spark", blend: "add", oneShot: true, life: 0.5, center: [kill.x, kill.y + 0.2, 0.12],
            box: [0.05, 0.05, 0], radial: 1.8, size: 0.03, color: e.by === "orb" ? [0.8, 0.7, 1] : [1, 0.6, 0.2], opacity: 1, fadeOut: 0.6 });
        for (const o of [m, ink, glow]) scene.add(o.mesh);
        scene.add(slash, zap.group);
        mons.push({ e, m, slash, zap, ink, glow, kill });
    }
    for (const o of [shop, gate, master, sword, orb, vortex, ...aura, motesNear]) scene.add(o.mesh);
    const CAM = [{ t: 25.6, x: 0.6, y: 0.66, zoom: 1.5 }, { t: 32, x: 0.5, y: 0.66, zoom: 1.4 }, { t: 38, x: 0.47, y: 0.66, zoom: 1.45 }];
    const swordPos = at(S, SWORD.u, SWORD.v, 0.6);
    return {
        scene, update(ctx) {
            const t = ctx.t, set2 = ctx.p >= SET2_FROM;
            let shake = 0;
            for (const it of mons) {
                const { e, m } = it, on = e.set === 0 || set2;
                const { s, age } = cycleOf(e, t);
                const life = e.life, alive = on && age >= 0 && age < life + 0.45;
                m.mesh.visible = alive;
                it.slash.visible = false;
                it.zap.u.uAlpha.value = 0;
                if (!alive) { it.ink.fire(-1e6); it.glow.fire(-1e6); continue; }
                const walk = Math.min(age, life);
                const pos = at(S, START_U - MON[e.kind].v * walk, GROUND_V + (WAVE.indexOf(e) % 3) * 0.012, 0.05 + (WAVE.indexOf(e) % 3) * 0.01);
                const hop = e.kind === "slime" ? Math.abs(Math.sin(walk * 5)) * 0.04 : Math.abs(Math.sin(walk * 7)) * 0.02;
                m.mesh.position.set(pos.x, pos.y + hop, pos.z);
                m.mesh.rotation.z = Math.sin(walk * 7) * 0.04;
                const hit = age - (life - 0.6);
                m.u.uFlash.value = hit > 0 && hit < 0.12 ? 0.85 : age >= life && age < life + 0.08 ? 1 : 0;
                m.u.uFlashColor.value.set(1, e.by === "orb" ? 0.9 : 0.7, e.by === "orb" ? 1 : 0.5);
                m.u.uDissolve.value = age >= life ? clamp((age - life) / 0.4) : 0;
                if (e.by !== "orb") {
                    const f = (age - (life - 0.5)) / 0.5;                // 검기: 0.5초 비행
                    if (f >= 0 && f < 1) {
                        it.slash.visible = true;
                        it.slash.position.lerpVectors(swordPos, new THREE.Vector3(pos.x, pos.y + S.h * 0.06, 0.6), f);
                        it.slash.scale.setScalar(0.7 + f * 0.6);
                        it.slash.material.opacity = 1 - f * 0.3;
                    }
                }
                if (e.by !== "sword") {
                    const z = age - (life - 0.05);
                    it.zap.u.uAlpha.value = z >= 0 && z < 0.22 ? (z < 0.06 || z > 0.12 ? 1 : 0.3) : 0;
                }
                it.ink.fire(s + life); it.glow.fire(s + life);
                it.ink.set(t); it.glow.set(t);
                if (age >= life && age < life + 0.3) shake = Math.max(shake, (e.kind === "ogre" ? 0.5 : 0.18) * (1 - (age - life) / 0.3));
            }
            view(camera, S, CAM, ctx, ctx.loop ? [0, 0] : [Math.sin(t * 80) * shake * 0.05, Math.cos(t * 67) * shake * 0.04], 0.003);
            const bob = (k, a) => Math.sin((2 * Math.PI * k * t) / L) * a;
            sword.mesh.position.copy(at(S, SWORD.u, SWORD.v + bob(2, 0.008), 0.6));
            sword.mesh.rotation.z = -0.5 + bob(1, 0.05);
            orb.mesh.position.copy(at(S, ORB.u, ORB.v + bob(3, 0.006), 0.6));
            master.mesh.position.y = at(S, 0.22, 1.08).y + bob(1, 0.004) * S.h;
            art.set(t);
            art.light(0, 0.645, 0.13, 0.07, [0.75, 0.82, 1], 0.25);
            art.light(1, 0.92, 0.7, 0.12, [0.75, 0.3, 1], 0.5 * flick(ctx, 8, 0.3));
            art.light(2, SWORD.u, SWORD.v, 0.08, [1, 0.5, 0.2], 0.35 * flick(ctx, 9, 0.4));
            art.light(3, ORB.u, ORB.v, 0.06, [0.7, 0.6, 1], 0.35 * flick(ctx, 10, 0.6, 30));
            art.light(4, 0.07, 0.72, 0.05, [1, 0.6, 0.25], 0.5 * flick(ctx, 11));
            for (const o of [vortex, ...aura, motesNear]) o.set(t);
            return { lift: [0.012, 0.008, 0.03], gain: [0.95, 0.92, 1.05], sat: 0.95, bloom: 0.75, threshold: 0.5, exposure: 1.05 };
        },
    };
}

// ── 4 vanish ────────────────────────────────────────────────
async function vanish({ camera }) {
    const scene = new THREE.Scene();
    const art = paint(await image(P.day));
    const S = art.size;
    scene.add(art.mesh);
    const beam = shaft({ w: S.w * 0.3, h: S.h * 0.85, x: at(S, 0.31, 0.56).x, y: at(S, 0.31, 0.56).y, angle: 0.36, alpha: 0.2, color: [0.75, 0.85, 1] });
    const dust = motes(S, { u: 0.3, v: 0.55, box: [S.w * 0.1, S.h * 0.32, 0.5], count: 160, size: 0.016, color: [0.8, 0.88, 1], seed: 15 });
    const coals = embers(S, 0.86, 0.79, { seed: 16, count: 16, box: [0.25, 0.02, 0.02], vel: [0, 0.18, 0], life: 2, opacity: 0.8 });
    for (const o of [beam, dust, coals]) scene.add(o.mesh);
    const CAM = [{ t: 38.6, x: 0.42, y: 0.5, zoom: 1.08 }, { t: 45, x: 0.5, y: 0.55, zoom: 1.2 }, { t: 51, x: 0.66, y: 0.62, zoom: 1.38 }];
    return {
        scene, update(ctx) {
            view(camera, S, CAM, ctx, [0, 0], 0.0025);
            const dim = 1 - 0.65 * smooth(ramp(ctx.p, 39, 50));
            art.set(ctx.t, { desat: 0.5, cool: [0.78, 0.88, 1.12] });
            art.light(0, 0.86, 0.77, 0.07, [1, 0.45, 0.15], 0.8 * dim * flick(ctx, 13, 0.5));
            art.light(1, 0.22, 0.22, 0.12, [0.7, 0.82, 1], 0.3);
            beam.u.uTime.value = ctx.t;
            dust.set(ctx.t);
            coals.set(ctx.t, 0.35 + 0.65 * dim);
            return { lift: [0, 0.004, 0.02], gain: [0.88, 0.94, 1.06], sat: 0.75, exposure: 0.92, bloom: 0.5, threshold: 0.6, vignette: 0.7 };
        },
    };
}

// ── 5 contract ──────────────────────────────────────────────
const SEAL_AT = 59.2;
async function contract({ camera }) {
    const scene = new THREE.Scene();
    const desk = paint(woodTex());
    const S = desk.size;
    scene.add(desk.mesh);
    const paper = parchmentTex(), script = scriptTex();
    const pw = S.w * 0.5, ph = pw * 0.72;
    const pmat = new THREE.ShaderMaterial({
        transparent: true, depthWrite: false,
        uniforms: { tMap: { value: paper }, tScript: { value: script }, uOpen: { value: 0 }, uWrite: { value: 0 } },
        vertexShader: "varying vec2 vUv; void main(){ vUv = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0); }",
        fragmentShader: `uniform sampler2D tMap, tScript; uniform float uOpen, uWrite; varying vec2 vUv;
void main(){ float y = 1.0 - vUv.y; if (y > uOpen) discard;
  vec3 c = texture2D(tMap, vUv).rgb;
  float line = floor((y - 0.2) / 0.07); float order = (y < 0.2 ? 0.0 : line + 1.0) + vUv.x;
  float ink = texture2D(tScript, vUv).r * smoothstep(order - 0.04, order, uWrite * 11.0);
  c = mix(c, vec3(0.12, 0.07, 0.05), ink * 0.85);
  float roll = smoothstep(uOpen - 0.06, uOpen, y); c *= 1.0 - roll * 0.45;
  gl_FragColor = vec4(c, 1.0); }`,
    });
    const sheet = new THREE.Mesh(new THREE.PlaneGeometry(pw, ph), pmat);
    sheet.position.set(0, 0.05, 0.05);
    sheet.rotation.z = -0.03;
    sheet.renderOrder = 3;
    const rod = new THREE.Mesh(new THREE.CylinderGeometry(0.07, 0.07, pw * 1.04, 24, 1), new THREE.MeshBasicMaterial({ map: paper, color: 0xb59a74 }));
    rod.rotation.z = Math.PI / 2 - 0.03;
    rod.renderOrder = 4;
    const seal = sprite(sealTex(), ph * 0.3, { order: 8 });
    const sealHome = new THREE.Vector3(pw * 0.3, -ph * 0.36, 0.08);
    const ring = new THREE.Mesh(new THREE.PlaneGeometry(1, 1), new THREE.MeshBasicMaterial({ map: SPRITES.ring, transparent: true,
        blending: THREE.AdditiveBlending, depthWrite: false, depthTest: false, color: new THREE.Color(1, 0.4, 0.25) }));
    ring.renderOrder = 9;
    ring.position.copy(sealHome);
    const drops = particles({ count: 40, seed: 51, texture: "drop", blend: "normal", oneShot: true, life: 0.7, align: true, stretch: 0.15,
        center: [sealHome.x, sealHome.y + 0.05, 0.1], box: [0.08, 0.03, 0], radial: 1.6, accel: [0, -3.2, 0], size: 0.035,
        color: [0.55, 0.06, 0.05], opacity: 1, fadeIn: 0.01, fadeOut: 0.4 });
    drops.fire(SEAL_AT);
    const flame = embers(S, 0.12, 0.2, { seed: 52, count: 22, z: 0.4 });
    const dust = motes(S, { u: 0.5, v: 0.5, z: 1.2, box: [S.w * 0.4, S.h * 0.4, 0.4], count: 50, size: 0.02, seed: 53, opacity: 0.4 });
    for (const o of [seal, drops, flame, dust]) scene.add(o.mesh);
    scene.add(sheet, rod, ring);
    const CAM = [{ t: 51.6, x: 0.5, y: 0.46, zoom: 1.04 }, { t: 58, x: 0.52, y: 0.5, zoom: 1.12 }, { t: 64, x: 0.62, y: 0.63, zoom: 1.45 }];
    return {
        scene, update(ctx) {
            view(camera, S, CAM, ctx, shakeAt(ctx, [{ t: SEAL_AT, amp: 0.55, decay: 8 }]), 0.0025);
            const open = smooth(ramp(ctx.p, 51.9, 53.3));
            pmat.uniforms.uOpen.value = 0.02 + open * 0.98;
            pmat.uniforms.uWrite.value = ramp(ctx.p, 53.3, 57.6);
            rod.position.set(0, 0.05 + ph / 2 - ph * (0.02 + open * 0.98), 0.12);
            rod.visible = open < 0.999;
            const drop = ramp(ctx.p, SEAL_AT - 0.35, SEAL_AT);
            seal.mesh.visible = ctx.p >= SEAL_AT - 0.35;
            seal.mesh.position.set(sealHome.x, sealHome.y - ph * 0.15, sealHome.z + (1 - drop * drop) * 3);
            const since = ctx.loop ? 9 : ctx.t - SEAL_AT;
            seal.u.uFlash.value = since >= 0 && since < 0.25 ? 0.6 * (1 - since / 0.25) : 0;
            seal.u.uFlashColor.value.set(1, 0.5, 0.3);
            ring.visible = since >= 0 && since < 0.6;
            ring.scale.setScalar(0.3 + since * 2.4);
            ring.material.opacity = 1 - since / 0.6;
            drops.set(ctx.t);
            flame.set(ctx.t); dust.set(ctx.t);
            desk.set(ctx.t, { exposure: 0.55 });
            desk.light(0, 0.12, 0.22, 0.35, [1, 0.6, 0.25], 0.55 * flick(ctx, 17));
            desk.light(1, 0.5, 0.5, 0.45, [1, 0.75, 0.45], 0.25);
            desk.light(2, 0.66, 0.78, 0.12, [1, 0.25, 0.1], since >= 0 && since < 1.5 ? 1.2 * (1 - since / 1.5) : 0);
            return { lift: [0.01, 0.005, 0], gain: [1.08, 0.97, 0.85], sat: 1.05, bloom: 0.55, threshold: 0.6, vignette: 0.8 };
        },
    };
}

// ── 6 circuit ───────────────────────────────────────────────
const GRID = { u: 0.33, v: 0.4 }, HAMMER = { u: 0.78, v: 0.21 };
async function circuit({ camera }) {
    const scene = new THREE.Scene();
    const art = paint(await image(P.circuit));
    const S = art.size;
    scene.add(art.mesh);
    const from = at(S, 0.49, 0.36, 0.25), to = at(S, HAMMER.u, HAMMER.v, 0.25);
    const life = periodic(1.2, L);
    const stream = particles({ count: 160, seed: 61, texture: "spark", blend: "add", life, align: true, stretch: 0.08,
        center: from.toArray(), box: [0.05, 0.6, 0.05], vel: to.clone().sub(from).divideScalar(life).toArray(), spread: [0.05, 0.25, 0],
        turb: 0.04, turbFreq: 9, size: 0.03, color: [1, 0.85, 0.45], color2: [1, 0.55, 0.15], opacity: 1, rate: 0, fadeIn: 0.1, fadeOut: 0.3 });
    const sparks = particles({ count: 120, seed: 62, texture: "spark", blend: "add", life: periodic(1, L), center: at(S, GRID.u, 0.39, 0.2).toArray(),
        box: [S.w * 0.17, S.h * 0.34, 0.02], vel: [0, 0.05, 0], spread: [0.15, 0.15, 0], size: 0.018, color: [1, 0.8, 0.4], opacity: 0.9, rate: 0, twinkle: 0.6 });
    const halo = particles({ count: 60, seed: 63, texture: "soft", blend: "add", life: periodic(1.5, L), center: at(S, HAMMER.u, HAMMER.v, 0.3).toArray(),
        box: [0.15, 0.15, 0.02], radial: 0.25, size: 0.07, color: [1, 0.75, 0.3], opacity: 0.5, rate: 0 });
    for (const o of [sparks, stream, halo]) scene.add(o.mesh);
    const CAM = [{ t: 64.6, x: 0.33, y: 0.4, zoom: 1.5 }, { t: 71, x: 0.42, y: 0.42, zoom: 1.14 }, { t: 77, x: 0.63, y: 0.36, zoom: 1.32 }];
    return {
        scene, update(ctx) {
            view(camera, S, CAM, ctx, [0, 0], 0.003);
            const lit = smooth(ramp(ctx.p, 65, 68.5)), flow = smooth(ramp(ctx.p, 71.2, 72.4));
            art.set(ctx.t, { exposure: 0.72 + 0.28 * lit });
            art.glow("gold", 0.25, 0.6, 0.12 + 0.1 * flow, [1, 0.75, 0.3], 0.18);
            art.wave(GRID.u, GRID.v, ctx.p < 65 ? -0.5 : lerp(0, 1.4, ramp(ctx.p, 65, 68.5)), 0.12);
            const pulse = 0.6 + 0.4 * (0.5 + 0.5 * osc(ctx.t, L, 3));
            art.light(0, HAMMER.u, HAMMER.v, 0.09, [1, 0.72, 0.3], flow * 1.3 * pulse);
            art.light(1, GRID.u, GRID.v, 0.3, [1, 0.7, 0.3], lit * 0.08 * pulse);
            sparks.set(ctx.t, lit); stream.set(ctx.t, flow); halo.set(ctx.t, flow);
            return { lift: [0.01, 0.006, 0], gain: [1.02, 0.97, 0.88], bloom: 0.6, threshold: 0.6, sat: 1.0 };
        },
    };
}

// ── 7 vow ───────────────────────────────────────────────────
const STRIKE_AT = [79, 80.4, 81.8];
async function forge({ camera }) {
    const scene = new THREE.Scene();
    const art = paint(await image(P.day));
    const S = art.size;
    scene.add(art.mesh);
    const fire = embers(S, 0.86, 0.78, { seed: 71, count: 60, box: [0.3, 0.05, 0.02], vel: [0, 0.4, 0], life: 1.5 });
    const bursts = STRIKE_AT.map((t, i) => {
        const b = particles({ count: 70, seed: 80 + i, texture: "spark", blend: "add", oneShot: true, life: 0.9, align: true, stretch: 0.06,
            center: at(S, 0.86, 0.8, 0.35).toArray(), box: [0.05, 0.02, 0], vel: [0, 1.0, 0], radial: 2.4, accel: [0, -2.6, 0], size: 0.025,
            color: [1, 0.85, 0.5], color2: [1, 0.35, 0.05], opacity: 1, fadeIn: 0.01, fadeOut: 0.5 });
        b.fire(t);
        return b;
    });
    for (const o of [fire, ...bursts]) scene.add(o.mesh);
    const hits = STRIKE_AT.map((t) => ({ t, amp: 0.35, decay: 9 }));
    const CAM = [{ t: 77.6, x: 0.8, y: 0.68, zoom: 1.75 }, { t: 84, x: 0.74, y: 0.66, zoom: 1.5 }];
    return {
        scene, update(ctx) {
            view(camera, S, CAM, ctx, shakeAt(ctx, hits), 0.003);
            const f = flashAt(ctx, hits.map((h) => ({ ...h, amp: 0.6 })));
            art.set(ctx.t);
            art.light(0, 0.86, 0.77, 0.09, [1, 0.5, 0.15], (1.2 + f * 2) * flick(ctx, 19, 0.35));
            art.light(1, 0.75, 0.55, 0.35, [1, 0.35, 0.1], 0.25 + f * 0.5);
            fire.set(ctx.t);
            for (const b of bursts) b.set(ctx.loop ? -1e6 : ctx.t);
            return { lift: [0.015, 0.005, 0], gain: [1.12, 0.95, 0.8], sat: 1.1, bloom: 0.8, threshold: 0.5, exposure: 1.05 + f * 0.2 };
        },
    };
}
async function vow({ camera }) {
    const scene = new THREE.Scene();
    const art = paint(await image(P.title), { depth: await data(P.depth), depthScale: 1.1 });
    const S = art.size;
    scene.add(art.mesh);
    art.glow("warm", 0.32, 0.62, 0.55, [1, 0.6, 0.25], 0.35);
    const ground = fog({ w: S.w * 1.4, h: S.h * 0.5, y: at(S, 0.5, 0.85).y, z: 0.45, color: [0.32, 0.27, 0.42], alpha: 0.4, scale: 3,
        density: 0.45, speed: [0.03, 0], band: [0, 0.75] });
    const rising = particles({ count: 120, seed: 91, texture: "spark", blend: "add", life: periodic(3, L), center: at(S, 0.5, 0.95, 0.8).toArray(),
        box: [S.w * 0.5, 0.1, 0.6], vel: [0.05, 0.6, 0], spread: [0.1, 0.25, 0], turb: 0.1, turbFreq: 2.1, size: 0.02,
        color: [1, 0.6, 0.25], color2: [0.8, 0.2, 0.05], opacity: 0.9, fadeOut: 0.5 });
    for (const o of [ground, rising]) scene.add(o.mesh);
    const CAM = [{ t: 84.6, x: 0.61, y: 0.62, zoom: 2.1 }, { t: 89.6, x: 0.5, y: 0.5, zoom: 1.0 }];
    return {
        scene, update(ctx) {
            view(camera, S, CAM, ctx, [0, 0], 0.0025);
            art.set(ctx.t);
            art.swirl(PORTAL.u, 0.6, 0.048, 0.16, ctx.t * 1.2, 0.4, [0.75, 0.3, 1]);
            art.light(0, 0.75, 0.57, 0.03, [1, 0.3, 0.9], 0.9 * flick(ctx, 23, 0.4));
            art.light(1, 0.975, 0.57, 0.03, [1, 0.3, 0.9], 0.9 * flick(ctx, 24, 0.4));
            art.light(2, PORTAL.u, 0.62, 0.1, [0.7, 0.3, 1], 0.5);
            art.light(3, 0.6, 0.43, 0.025, [1, 0.6, 0.25], 0.9 * flick(ctx, 25));
            art.light(4, 0.5, 0.65, 0.025, [1, 0.6, 0.25], 0.9 * flick(ctx, 26));
            art.light(5, 0.735, 0.1, 0.06, [0.75, 0.82, 1], 0.3);
            ground.u.uTime.value = ctx.t;
            rising.set(ctx.t);
            return { lift: [0.01, 0.01, 0.03], gain: [0.92, 0.92, 1.06], sat: 0.95, bloom: 0.7, threshold: 0.52 };
        },
    };
}

// ── 필름 ─────────────────────────────────────────────────────
const BEATS = [
    [0, 5, 1.0], [5, 12, 5], [12, 19.5, 13.3], [19.5, 25, 19.5], [25, 32, 26], [32, 38, 32], [38, 45, 39],
    [45, 51, 45], [51, 58, 52], [58, 64, 58], [64, 71, 65], [71, 77, 71], [77, 84, 78], [84, 92, 85],
].map(([start, hold, text]) => ({ start, hold, text }));
// 전투 비트(5 · 6)의 효과음 큐: 행동 구간 · 루프 구간(주기 6초) 모두 같은 전투 일정에서
BEATS[4].cues = battleEvents(SW(25), 32, false);
BEATS[4].loopCues = battleEvents(32, 32 + L, false).map((c) => ({ t: c.t - 32, sound: c.sound }));
BEATS[5].cues = battleEvents(32, 38, true);
BEATS[5].loopCues = battleEvents(38, 38 + L, true).map((c) => ({ t: c.t - 38, sound: c.sound }));

export const INTRO = {
    id: "intro", group: "intro", dir: "assets/video/intro", loop: L, logo_at: 88.6,
    stages: [
        { id: "peace", start: 0, music: "intro_calm" }, { id: "storm", start: SW(12), music: "intro_storm" },
        { id: "defense", start: SW(25), music: "intro_storm" }, { id: "vanish", start: SW(38), music: "intro_cold" },
        { id: "contract", start: SW(51), music: "intro_calm" }, { id: "circuit", start: SW(64), music: "intro_rise" },
        { id: "vow", start: SW(77), music: "intro_rise" },
    ],
    beats: BEATS,
    cues: [
        { t: 13.1, sound: "intro_thunder" }, { t: 14.2, sound: "title_thunder" }, { t: 14.5, sound: "portal_open" }, { t: 19.85, sound: "barrier_rise" },
        { t: 21.8, sound: "title_thunder" }, { t: 39.2, sound: "master_toll" }, { t: 51.9, sound: "parchment_unroll" },
        { t: 53.3, sound: "quill_scratch" }, { t: SEAL_AT, sound: "seal_stamp" }, { t: 65, sound: "forge_charge" },
        { t: 71.2, sound: "resonance_burst" }, ...STRIKE_AT.map((t) => ({ t, sound: "forge_strike" })),
        { t: 85, sound: "title_thunder" }, { t: 88.6, sound: "forge_breakthrough" },
    ],
    shots: [
        { from: 0, to: SW(12), make: peace }, { from: SW(12), to: SW(25), make: storm }, { from: SW(25), to: SW(38), make: defense },
        { from: SW(38), to: SW(51), make: vanish }, { from: SW(51), to: SW(64), make: contract }, { from: SW(64), to: SW(77), make: circuit },
        { from: SW(77), to: SW(84), make: forge }, { from: SW(84), to: 999, make: vow },
    ],
    fade(t) {
        if (t < 1.4) return 1 - smooth(t / 1.4);
        for (const c of CUTS) {
            if (t >= c && t < c + 0.6) return smooth((t - c) / 0.6);
            if (t >= c + 0.6 && t < c + 1.4) return 1 - smooth((t - c - 0.6) / 0.8);
        }
        return 0;
    },
    preload: Object.values(P).map((p) => () => image(p)),
};
void W; void rng;
