// shaders/idle_sway.glsl
// 정지 원화의 부분 흔들림 (ui/IdleSwayShader — 수치 data/idle_anim.lua 의 sway). 그림 전체를 늘이지 않고,
// 흔들 곳(머리카락 · 망토 · 옷자락)의 텍스처 좌표만 여러 주파수의 바람 파동으로 민다.
//   use_mask = 1 : mask 의 밝기(흰색 = 흔들림 · 검정 = 고정)를 그림 전체 UV 로 읽는다
//   use_mask = 0 : 기본 보호 — focus(x, y, w, h — 보이는 영역) 안에서 가장자리 · 위쪽만 흔들고 얼굴 원과 바닥은 고정
extern Image mask;
extern number use_mask;
extern number time;       // 개체 위상 · 빠르기가 이미 들어간 시각
extern number amount;     // 가장 크게 밀리는 거리 (focus 폭의 몫)
extern vec4 focus;
extern vec2 face;
extern number face_r;
extern number edge;
extern number top;
extern vec2 ground;

vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen)
{
    vec2 n = (uv - focus.xy) / focus.zw;
    number weight;
    if (use_mask > 0.5) {
        weight = Texel(mask, uv).r;
    } else {
        number side = smoothstep(edge, 0.5, abs(n.x - 0.5));
        number crown = 1.0 - smoothstep(0.0, top, n.y);
        weight = max(side, crown * 0.7);
        weight *= smoothstep(face_r, face_r * 1.8, distance(n, face));
        weight *= 1.0 - smoothstep(ground.x, ground.y, n.y);
    }
    number wave = sin(time * 1.9 + n.y * 7.0) * 0.6
        + sin(time * 3.1 + n.y * 13.0 + n.x * 5.0) * 0.3
        + sin(time * 5.3 + n.x * 17.0) * 0.1;
    number lift = sin(time * 2.3 + n.x * 9.0) * 0.3;
    vec2 moved = uv + vec2(wave, lift) * amount * weight * focus.zw;
    return Texel(tex, clamp(moved, 0.0, 1.0)) * color;
}
