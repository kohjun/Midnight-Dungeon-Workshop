// tools/cinematics/render.mjs
// three.js 시네마틱(인트로 · 엔딩)을 헤드리스 Edge/Chrome 으로 프레임 단위로 렌더해 Ogg Theora 클립으로 굽는다 (개발 전용, 배포 제외).
//
//   node tools/cinematics/render.mjs [intro|endings|all|<클립 id> ...] [--only beat03,beat03_loop] [--frames N] [--q 6] [--resume]
//   --resume : 이미 다 구운 클립(파일이 있다)은 건너뛴다 — 굽는 중의 클립은 <이름>.part 에 쓰고 다 끝나야 이름을 바꾼다
//
// 흐름: 저장소 루트를 작은 정적 서버로 열고 → 브라우저를 --headless 로 띄워 DevTools 프로토콜(Node 내장 WebSocket)로
// tools/cinematics/cinema.html 을 연다 → 페이지의 __plan() 이 클립 목록(id · 시작 시각 · 길이 · 루프 여부)을 주고 →
// 클립마다 __frame(id, i) 가 그 프레임을 결정론적으로 그려 PNG(base64)를 돌려준다 → ffmpeg 가 PNG 파이프를 Theora(.ogv)로.
// 루프 클립은 페이지가 R(T + t) 와 R(T + t - L) 를 t / L 로 섞어 그려 끝과 처음이 이어진다 (cinema.js 의 loop 렌더).
// 클립마다 페이지를 새로 연다 (만든 장면 · 텍스처가 GPU 에 쌓여 내장 그래픽에서 8클립쯤 뒤 페이지가 멈췄다, 2026-12-04) —
// 한 프레임이 FRAME_TIMEOUT 안에 안 오면 브라우저를 다시 띄워 그 클립을 처음부터 한 번 더 굽는다.
// 마지막에 data/cinematics.lua (게임이 읽는 시간표 — 장면 · 비트 · 효과음 큐 · 클립 파일)를 다시 쓴다.
// 필요: Node 22+ (WebSocket), ffmpeg(libtheora) — PATH, Edge 또는 Chrome. three.js 는 tools/cinematics/vendor 에 있다.

import { spawn } from "node:child_process";
import { createServer } from "node:http";
import { readFile, mkdir, writeFile, mkdtemp, rm, rename } from "node:fs/promises";
import { existsSync, readFileSync } from "node:fs";
import { join, dirname, extname, resolve, sep } from "node:path";
import { tmpdir } from "node:os";
import { fileURLToPath } from "node:url";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "..", "..");
const BROWSERS = [
    "C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe",
    "C:/Program Files/Microsoft/Edge/Application/msedge.exe",
    "C:/Program Files/Google/Chrome/Application/chrome.exe",
];
const TYPES = { ".html": "text/html", ".js": "text/javascript", ".mjs": "text/javascript", ".png": "image/png",
    ".jpg": "image/jpeg", ".json": "application/json" };

const args = process.argv.slice(2);
const flag = (name, fallback) => {
    const i = args.indexOf(name);
    return i >= 0 ? args[i + 1] : fallback;
};
const targets = args.filter((a, i) => !a.startsWith("--") && !(i > 0 && args[i - 1].startsWith("--")));
const only = flag("--only", null)?.split(",");
const maxFrames = Number(flag("--frames", "0"));
const quality = flag("--q", "6");
// Theora 인코더: 어떤 ffmpeg 빌드의 libtheora 는 인터 프레임을 LÖVE(libtheora 디코더)가 깨진 화면으로 읽는다 (2026-12 gyan 8.1 full_build —
// ffmpeg 자신도 "unpack_block_qpis" · "Coefficient index overflow" 를 낸다). 그럴 때는 --ffmpeg 나 FFMPEG_THEORA 로 다른 빌드를 준다
// (BtbN 빌드는 정상). 바꾼 뒤에는 꼭 게임 안에서 한 클립을 재생해 본다.
const FFMPEG = flag("--ffmpeg", process.env.FFMPEG_THEORA || "ffmpeg");
const FRAME_TIMEOUT = 90_000;
const resume = args.includes("--resume");

function within(promise, ms, what) {
    let timer;
    return Promise.race([promise, new Promise((_, bad) => { timer = setTimeout(() => bad(new Error("timeout: " + what)), ms); })])
        .finally(() => clearTimeout(timer));
}

function serve() {
    const server = createServer(async (req, res) => {
        const path = resolve(ROOT, "." + decodeURIComponent(new URL(req.url, "http://x").pathname));
        if (!path.startsWith(ROOT + sep)) {
            res.writeHead(403).end();
            return;
        }
        try {
            const body = await readFile(path);
            res.writeHead(200, { "Content-Type": TYPES[extname(path)] || "application/octet-stream" }).end(body);
        } catch {
            res.writeHead(404).end();
        }
    });
    return new Promise((ok) => server.listen(0, "127.0.0.1", () => ok(server)));
}

async function launch() {
    const exe = BROWSERS.find((p) => existsSync(p));
    if (!exe) throw new Error("no Edge/Chrome found");
    const profile = await mkdtemp(join(tmpdir(), "cinema-"));
    const proc = spawn(exe, ["--headless=new", "--remote-debugging-port=0", `--user-data-dir=${profile}`,
        "--window-size=1280,720", "--use-angle=d3d11", "--ignore-gpu-blocklist", "--enable-gpu-rasterization",
        "--no-first-run", "--no-default-browser-check", "--mute-audio", "about:blank"], { stdio: "ignore" });
    let port = null;
    for (let i = 0; i < 100 && port === null; i++) {
        await new Promise((ok) => setTimeout(ok, 100));
        const file = join(profile, "DevToolsActivePort");
        if (existsSync(file)) port = readFileSync(file, "utf8").split("\n")[0].trim() || null;
    }
    if (!port) throw new Error("browser did not open a DevTools port");
    return { proc, profile, port };
}

class Cdp {
    constructor(ws) {
        this.ws = ws;
        this.seq = 0;
        this.wait = new Map();
        ws.onmessage = (e) => {
            const msg = JSON.parse(e.data);
            if (msg.id && this.wait.has(msg.id)) {
                const { ok, bad } = this.wait.get(msg.id);
                this.wait.delete(msg.id);
                msg.error ? bad(new Error(msg.error.message)) : ok(msg.result);
            } else if (msg.method === "Runtime.consoleAPICalled") {
                console.log("[page]", msg.params.args.map((a) => a.value ?? a.description).join(" "));
            } else if (msg.method === "Runtime.exceptionThrown") {
                console.log("[page error]", msg.params.exceptionDetails.exception?.description || msg.params.exceptionDetails.text);
            }
        };
    }
    static async open(url) {
        const ws = new WebSocket(url);
        await new Promise((ok, bad) => { ws.onopen = ok; ws.onerror = bad; });
        return new Cdp(ws);
    }
    send(method, params = {}) {
        const id = ++this.seq;
        this.ws.send(JSON.stringify({ id, method, params }));
        return new Promise((ok, bad) => this.wait.set(id, { ok, bad }));
    }
    // DevTools Runtime.evaluate on our own cinema.html page (local static server) — only calls the page's __plan / __frame / __lua
    async eval(expression) {
        const r = await this.send("Runtime.evaluate", { expression, awaitPromise: true, returnByValue: true });
        if (r.exceptionDetails) throw new Error(r.exceptionDetails.exception?.description || r.exceptionDetails.text);
        return r.result.value;
    }
}

function encoder(out) {
    const ff = spawn(FFMPEG, ["-v", "error", "-y", "-f", "image2pipe", "-framerate", "30", "-c:v", "png", "-i", "-",
        "-c:v", "libtheora", "-q:v", quality, "-g", "30", "-pix_fmt", "yuv420p", "-f", "ogg", out], { stdio: ["pipe", "inherit", "inherit"] });
    const done = new Promise((ok, bad) => ff.on("close", (code) => (code === 0 ? ok() : bad(new Error("ffmpeg " + code)))));
    return { ff, done };
}

// 브라우저 하나 + 그 페이지의 DevTools 연결
async function session() {
    const browser = await launch();
    const list = await (await fetch(`http://127.0.0.1:${browser.port}/json/list`)).json();
    const cdp = await Cdp.open(list.find((t) => t.type === "page").webSocketDebuggerUrl);
    await cdp.send("Runtime.enable");
    await cdp.send("Page.enable");
    return { browser, cdp };
}

async function close({ browser, cdp }) {
    try { cdp.ws.close(); } catch { /* 이미 닫힘 */ }
    browser.proc.kill();
    await new Promise((ok) => setTimeout(ok, 500));
    await rm(browser.profile, { recursive: true, force: true }).catch(() => {});
}

// cinema.html 을 (다시) 열고 준비될 때까지 — 앞 클립이 만든 장면 · 텍스처를 모두 버린다
async function load(cdp, base) {
    await cdp.send("Page.navigate", { url: `${base}/tools/cinematics/cinema.html?render=1` });
    await new Promise((ok) => setTimeout(ok, 300));
    for (let i = 0; i < 600; i++) {
        if (await cdp.eval("window.__ready === true").catch(() => false)) return;
        await new Promise((ok) => setTimeout(ok, 100));
    }
    throw new Error("cinema.html did not get ready");
}

async function renderClip(cdp, clip) {
    const out = join(ROOT, clip.file);
    await mkdir(dirname(out), { recursive: true });
    const part = out + ".part";
    const frames = maxFrames > 0 ? Math.min(maxFrames, clip.frames) : clip.frames;
    const t0 = Date.now();
    const { ff, done } = encoder(part);
    try {
        for (let i = 0; i < frames; i++) {
            const b64 = await within(cdp.eval(`window.__frame(${JSON.stringify(clip.id)}, ${i})`), FRAME_TIMEOUT, `${clip.id} frame ${i}`);
            if (!ff.stdin.write(Buffer.from(b64, "base64"))) await new Promise((ok) => ff.stdin.once("drain", ok));
        }
    } catch (e) {
        ff.kill();
        await done.catch(() => {});
        await rm(part, { force: true });
        throw e;
    }
    ff.stdin.end();
    await done;
    await rm(out, { force: true });
    await rename(part, out);
    console.log(`${clip.id}: ${frames} frames -> ${clip.file} (${((Date.now() - t0) / 1000).toFixed(1)} s)`);
}

async function main() {
    const server = await serve();
    const base = `http://127.0.0.1:${server.address().port}`;
    let live = await session();
    try {
        await load(live.cdp, base);
        console.log("renderer:", await live.cdp.eval("window.__gpu()"));
        const stills = flag("--stills", null);       // --stills intro:3,14.3 (--out 폴더) — 그 시각의 PNG 만 (눈으로 확인)
        if (stills) {
            const [film, times] = stills.split(":");
            const dir = resolve(flag("--out", join(ROOT, "_raw_cinema")));
            await mkdir(dir, { recursive: true });
            for (const t of times.split(",")) {
                const b64 = await live.cdp.eval(`window.__still(${JSON.stringify(film)}, ${Number(t)})`);
                await writeFile(join(dir, `${film}_${t}.png`), Buffer.from(b64, "base64"));
            }
            console.log(`stills -> ${dir}`);
            return;
        }
        if (args.includes("--lua")) {
            await writeFile(join(ROOT, "data", "cinematics.lua"), await live.cdp.eval("window.__lua()"), "utf8");
            console.log("wrote data/cinematics.lua");
            return;
        }
        const plan = await live.cdp.eval("window.__plan()");
        const wanted = targets.length === 0 || targets.includes("all") ? null : targets;
        const clips = plan.clips.filter((c) =>
            (!wanted || wanted.includes(c.group) || wanted.includes(c.id)) && (!only || only.includes(c.id)));
        for (const clip of clips) {
            if (resume && existsSync(join(ROOT, clip.file))) {
                console.log(`${clip.id}: kept (already rendered)`);
                continue;
            }
            for (let attempt = 1; ; attempt++) {
                try {
                    await load(live.cdp, base);
                    await renderClip(live.cdp, clip);
                    break;
                } catch (e) {
                    if (attempt >= 2) throw e;
                    console.log(`${clip.id}: ${e.message} - restarting the browser`);
                    await close(live);
                    live = await session();
                }
            }
        }
        if (!only && maxFrames === 0 && (wanted === null)) {
            await load(live.cdp, base);
            await writeFile(join(ROOT, "data", "cinematics.lua"), await live.cdp.eval("window.__lua()"), "utf8");
            console.log("wrote data/cinematics.lua");
        } else {
            console.log("(data/cinematics.lua not rewritten — render 'all' without --only / --frames to refresh it)");
        }
    } finally {
        await close(live);
        server.close();
    }
}

main().catch((e) => {
    console.error(e);
    process.exit(1);
});
