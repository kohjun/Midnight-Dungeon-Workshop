// tools/cinematics/cinema.js
// 시네마틱 본체: 필름(intro.js · endings.js)의 장면(shot)을 시각 t 로 그린다. render.mjs 가 부르는 창구는
//   __plan()        → 굽을 클립 목록 { id, group, file, frames, start, loop, T }
//   __frame(id, i)  → 그 클립의 i 번째 프레임을 그려 PNG base64
//   __lua()         → data/cinematics.lua 내용 (게임이 읽는 시간표)
// 루프 클립 = 비트의 hold 시각 T 에서 멈춘 장면: frame(t) = mix(R(T + t), R(T + t - L), t / L) — 둘 다 카메라 · 진행을 T 에
// 고정(pin)하고 단발 사건은 끈다. 처음 = R(T) = 행동 클립의 다음 프레임, 끝 → R(T) 로 돌아와 이어진다.
// 미리보기: cinema.html?film=intro&t=12 (그 시각) · &play=1 (실시간 재생, Space 일시정지 · ←→ 1초) · &clip=b03_loop
import * as THREE from "three";
import { W, H, FPS, FOV, makeSprites } from "./kit.js";
import { Post } from "./post.js";
import { INTRO } from "./intro.js";
import { ENDINGS } from "./endings.js";

const renderer = new THREE.WebGLRenderer({ antialias: false, preserveDrawingBuffer: true, powerPreference: "high-performance" });
renderer.setPixelRatio(1);
renderer.setSize(W, H);
renderer.autoClear = true;
document.body.appendChild(renderer.domElement);
const post = new Post(renderer);
makeSprites();

const FILMS = [INTRO, ...ENDINGS];
const built = new Map();         // shot → 만든 장면

async function shotFor(film, t) {
    const shot = film.shots.find((s) => t >= s.from && t < s.to) || film.shots[film.shots.length - 1];
    if (!built.has(shot)) {
        const camera = new THREE.PerspectiveCamera(FOV, W / H, 0.05, 100);
        const made = await shot.make({ camera });
        made.camera = made.camera || camera;
        built.set(shot, made);
    }
    return built.get(shot);
}

// 시각 t 를 target 에 그린다. pin = 루프 기준 시각(없으면 행동)
async function draw(film, t, frame, target, pin = null) {
    const shot = await shotFor(film, pin === null ? t : pin);
    const ctx = { t, p: pin === null ? t : pin, loop: pin !== null, L: film.loop, frame, film };
    const grade = shot.update(ctx) || {};
    grade.fade = pin === null && film.fade ? film.fade(t) : 0;
    post.render(shot.scene, shot.camera, grade, frame, target);
}

function clips() {
    const list = [];
    for (const film of FILMS) {
        film.beats.forEach((beat, i) => {
            const n = String(i + 1).padStart(2, "0");
            const name = film.beats.length > 1 ? `b${n}` : film.id;
            list.push({ id: `${film.id}:${name}`, group: film.group, film: film.id, file: `${film.dir}/${name}.ogv`,
                start: beat.start, frames: Math.round((beat.hold - beat.start) * FPS), loop: false });
            list.push({ id: `${film.id}:${name}_loop`, group: film.group, film: film.id, file: `${film.dir}/${name}_loop.ogv`,
                start: 0, T: beat.hold, frames: Math.round(film.loop * FPS), loop: true });
        });
    }
    return list;
}

async function renderClipFrame(clip, i) {
    const film = FILMS.find((f) => f.id === clip.film);
    if (!clip.loop) {
        await draw(film, clip.start + i / FPS, i, null);
        return;
    }
    const t = i / FPS, L = film.loop;
    await draw(film, clip.T + t, i, post.rtA, clip.T);
    await draw(film, clip.T + t - L, i, post.rtB, clip.T);
    post.blend(t / L);
}

// ── Lua 시간표 ───────────────────────────────────────────────
function lua(value, indent = "") {
    if (Array.isArray(value)) {
        const inner = value.map((v) => indent + "    " + lua(v, indent + "    ") + ",").join("\n");
        return value.length && typeof value[0] === "object" ? "{\n" + inner + "\n" + indent + "}" : "{ " + value.map((v) => lua(v)).join(", ") + " }";
    }
    if (value && typeof value === "object") {
        const parts = Object.entries(value).filter(([, v]) => v !== undefined).map(([k, v]) => `${k} = ${lua(v, indent)}`);
        return "{ " + parts.join(", ") + " }";
    }
    if (typeof value === "number") return String(Math.round(value * 1000) / 1000);
    return JSON.stringify(value);
}
function filmTable(film) {
    const files = clips().filter((c) => c.film === film.id);
    const beats = film.beats.map((b, i) => ({ start: b.start, hold: b.hold, text_at: b.text ?? b.start,
        action: files[i * 2].file, loop: files[i * 2 + 1].file, loop_cues: b.loopCues }));
    const cues = [...(film.cues || []), ...film.beats.flatMap((b) => b.cues || [])].sort((a, b) => a.t - b.t);
    return { loop: film.loop, stages: film.stages, beats, cues, logo_at: film.logo_at };
}
function luaFile() {
    const lines = ["-- data/cinematics.lua",
        "-- three.js 로 미리 그린 시네마틱 영상의 시간표 (tools/cinematics/render.mjs 가 만든다 — 손으로 고치지 말고 intro.js · endings.js 를 고친 뒤 다시 굽는다).",
        "-- 비트마다 행동 클립(action: start → hold) + 루프 클립(loop: hold 에서 멈춘 장면, 끝과 처음이 이어진다).",
        "-- 게임(states/IntroState · EndingState)은 행동 클립이 끝나면 루프 클립을 되풀이하며 입력을 기다리고, 효과음 큐(cues)는 시각 t 를 지날 때 Audio.play 한다.",
        "-- music = 장면별 배경음 (data/audio.lua 의 scenes). 영상 파일이 없으면 예전 코드 연출로 돌아간다.",
        "", "return {"];
    lines.push("    intro = " + lua(filmTable(INTRO), "    ") + ",");
    lines.push("    endings = {");
    for (const film of ENDINGS) lines.push(`        ${film.ending} = ` + lua(filmTable(film), "        ") + ",");
    lines.push("    },", "}", "");
    return lines.join("\n");
}

// ── 창구 ────────────────────────────────────────────────────
const assets = [];
for (const film of FILMS) for (const p of film.preload || []) assets.push(p());
await Promise.all(assets);
window.__gpu = () => {
    const gl = renderer.getContext();
    const ext = gl.getExtension("WEBGL_debug_renderer_info");
    return ext ? gl.getParameter(ext.UNMASKED_RENDERER_WEBGL) : "unknown";
};
window.__plan = () => ({ clips: clips().map(({ id, group, film, file, frames, start, loop, T }) => ({ id, group, film, file, frames, start, loop, T })) });
window.__frame = async (id, i) => {
    await renderClipFrame(clips().find((c) => c.id === id), i);
    return renderer.domElement.toDataURL("image/png").split(",")[1];
};
window.__lua = luaFile;
window.__still = async (filmId, t) => {     // film:loop@T+x 같은 루프 미리보기는 미리보기 창에서
    await draw(FILMS.find((f) => f.id === filmId), t, Math.round(t * FPS), null);
    return renderer.domElement.toDataURL("image/png").split(",")[1];
};
window.__ready = true;

// ── 미리보기 ─────────────────────────────────────────────────
const params = new URLSearchParams(location.search);
if (!params.has("render")) {
    const film = FILMS.find((f) => f.id === (params.get("film") || "intro")) || INTRO;
    const info = document.createElement("div");
    info.style.cssText = "position:fixed;left:8px;top:8px;color:#fff;font:14px monospace;background:#0008;padding:4px 8px";
    document.body.appendChild(info);
    const clipId = params.get("clip");
    let t = Number(params.get("t") || 0), playing = params.has("play"), last = performance.now(), frame = 0, busy = false;
    addEventListener("keydown", (e) => {
        if (e.code === "Space") playing = !playing;
        if (e.code === "ArrowRight") t += 1;
        if (e.code === "ArrowLeft") t = Math.max(0, t - 1);
    });
    const tick = async (now) => {
        if (playing) t += (now - last) / 1000;
        last = now;
        if (!busy) {
            busy = true;
            if (clipId) {
                const clip = clips().find((c) => c.id === `${film.id}:${clipId}`);
                const n = clip.frames;
                await renderClipFrame(clip, Math.floor(t * FPS) % n);
            } else {
                await draw(film, t, frame++, null);
            }
            info.textContent = `${film.id} t=${t.toFixed(2)}${clipId ? " " + clipId : ""}`;
            busy = false;
        }
        requestAnimationFrame(tick);
    };
    requestAnimationFrame(tick);
}
