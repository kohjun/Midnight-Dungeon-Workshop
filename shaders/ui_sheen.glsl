// shaders/ui_sheen.glsl
// UI 버튼 강조 · 호버/클릭 스윕 · 돌파 각성 카드 · 알림 배너용 금속 광택 셰이더 (ui/UiSheen).
// 둥근 사각형 SDF 로 자체 클리핑하므로 스텐실 비용 없이 9-슬라이스 프레임과 매끈하게 합쳐진다.
//   rect_size  : 사각형 논리 크기 (w, h)
//   corner     : 모서리 반지름 (px)
//   sweep      : 대각선 빛줄기 위치 (-0.35 ~ 1.45)
//   band_alpha : 대각선 빛줄기 세기
//   rim_alpha  : 테두리 금속 맥동 세기
//   time       : 초
//   tint       : 금속 빛 색

extern vec2 rect_size;
extern number corner;
extern number sweep;
extern number band_alpha;
extern number rim_alpha;
extern number time;
extern vec3 tint;

vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen)
{
    vec2 half_size = rect_size * 0.5;
    float c = min(corner, min(half_size.x, half_size.y));
    vec2 q = abs((uv - 0.5) * rect_size) - (half_size - vec2(c));
    float sdf = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - c;
    float inside = 1.0 - smoothstep(-1.1, 0.5, sdf);
    if (inside <= 0.001) {
        return vec4(0.0);
    }

    float rim = smoothstep(-5.5, -0.8, sdf) * inside;
    float angle = atan(uv.y - 0.5, uv.x - 0.5);
    float rim_wave = 0.62 + 0.38 * sin(angle * 3.0 - time * 2.6);

    float diag = uv.x * 0.84 + uv.y * 0.34;
    float band = exp(-pow((diag - sweep) / 0.088, 2.0));
    float echo = exp(-pow((diag - (sweep - 0.11)) / 0.028, 2.0)) * 0.42;

    float gloss = (band + echo) * band_alpha + rim * rim_alpha * rim_wave;
    vec3 hot = vec3(1.0, 0.98, 0.90);
    vec3 rgb = mix(tint, hot, clamp(band * 0.65 + rim * 0.25, 0.0, 1.0));
    return vec4(rgb, clamp(gloss * inside * color.a, 0.0, 1.0));
}
