// shaders/impact_ring.glsl
// 전투 · 강화 · 저스트 가드 · 클릭 파동용 방사형 충격파 셰이더 (ui/ShockwaveShader).
// 1x1 흰 텍스처를 링 경계 사각형에 늘려 그리므로 uv 는 항상 0~1 정규화 좌표다.
//   progress  : 진행도 0 → 1
//   thickness : 정규화 링 두께 (0.04 ~ 0.28)
//   seed      : 링별 위상 시드 (파형 변조)
//   ink_mode  : 0 = 발광 에너지 충격파 (add) / 1 = 굵은 먹물 파동 (alpha)
//   intensity : 광도 배율 (data/ui.lua 의 fx.shader_intensity)

extern number progress;
extern number thickness;
extern number seed;
extern number ink_mode;
extern number intensity;

vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen)
{
    vec2 p = uv * 2.0 - 1.0;
    float r = length(p);
    if (r >= 1.0) {
        return vec4(0.0);
    }
    float a = atan(p.y, p.x);
    float harmonic = sin(a * 7.0 + seed) * 0.5
        + cos(a * 11.0 - seed * 1.3) * 0.32
        + sin(a * 17.0 + progress * 6.5) * 0.18;
    float wobble = harmonic * (ink_mode > 0.5 ? 0.042 : 0.024);
    float rc = mix(0.84, 0.89, progress) + wobble;
    float dist = r - rc;
    float w = max(0.018, thickness);
    float core = exp(-(dist * dist) / (w * w * 0.22));
    float tail = smoothstep(rc - w * 2.6, rc, r) * (1.0 - smoothstep(rc, rc + w * 0.85, r));
    float mask = 1.0 - smoothstep(0.92, 1.0, r);

    if (ink_mode > 0.5) {
        float brush = 0.78 + 0.22 * sin(a * 9.0 + seed * 1.7);
        float alpha = clamp((core * 0.96 + tail * 0.42) * brush * mask * color.a, 0.0, 1.0);
        return vec4(color.rgb, alpha);
    }

    float shimmer = 0.82 + 0.18 * sin(a * 13.0 + seed * 2.1 - progress * 8.0);
    vec3 white_hot = vec3(1.0, 0.98, 0.91);
    vec3 rgb = mix(color.rgb, white_hot, core * 0.65);
    float alpha = clamp((core * 0.92 + tail * 0.56 * shimmer) * mask * color.a * intensity, 0.0, 1.0);
    return vec4(rgb, alpha);
}
