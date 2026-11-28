// shaders/forge_heat.glsl
// 용광로 오버클럭(+2~+10) 가열 아지랑이 · 파괴 용암 균열 셰이더 (ui/ForgeShader).
//   mode     : 0 = 가열(heat: 붉은빛→백황금 맥동 + 상승 열기 파동) / 1 = 파괴 균열(shatter: 방사형 용암 균열 + 그을림)
//   progress : 진행도 0 → 1
//   time     : 초
//   intensity: 강도 배율

extern number mode;
extern number progress;
extern number time;
extern number intensity;

vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen)
{
    vec2 p = uv * 2.0 - 1.0;
    float r = length(p);
    if (mode < 0.5) {
        // 가열 모드: 아래에서 위로 타오르는 용광로 열기 + 백황금 중심 맥동
        float box_mask = (1.0 - smoothstep(0.76, 1.0, abs(p.x))) * (1.0 - smoothstep(0.76, 1.0, abs(p.y)));
        float flow = sin(p.x * 6.5 + sin(p.y * 4.0 + time * 7.5) * 1.2) * 0.5
            + cos((p.y + time * 2.2) * 9.0 + p.x * 3.0) * 0.5;
        float flame = 0.70 + 0.30 * flow;
        float core = exp(-r * r * mix(2.2, 1.15, progress));
        float hot_center = exp(-r * r * 5.2);
        float pulse = 0.78 + 0.22 * sin(time * (12.0 + 36.0 * progress));
        vec3 crimson = vec3(1.0, 0.20, 0.05);
        vec3 amber = vec3(1.0, 0.62, 0.14);
        vec3 white_gold = vec3(1.0, 0.96, 0.78);
        vec3 rgb = mix(crimson, amber, clamp(progress * 0.75 + core * 0.45, 0.0, 1.0));
        rgb = mix(rgb, white_gold, clamp(hot_center * (0.45 + 0.55 * progress), 0.0, 1.0));
        float rim = smoothstep(0.58, 0.90, max(abs(p.x), abs(p.y))) * box_mask;
        float alpha = (core * 0.92 * flame + hot_center * 0.65 + rim * 0.62) * pulse * (0.45 + 0.55 * progress) * box_mask;
        return vec4(rgb, clamp(alpha * color.a * intensity, 0.0, 1.0));
    }

    // 파괴 균열 모드: 중심에서 강렬하게 갈라지는 방사형 용암 균열
    if (r >= 1.0) {
        return vec4(0.0);
    }
    float fade = clamp(1.0 - progress, 0.0, 1.0);
    float angle = atan(p.y, p.x);
    float bend = sin(r * 11.0 + angle * 3.0) * 0.14 + cos(r * 21.0 - angle * 5.0) * 0.06;
    float rays = abs(sin((angle + bend) * 4.5));
    float branch = abs(sin((angle * 2.0 - bend * 1.5 + 0.9) * 4.5));
    float crack = exp(-pow(rays / mix(0.085, 0.135, fade), 2.0));
    float sub = exp(-pow(branch / 0.075, 2.0)) * smoothstep(0.22, 0.50, r) * 0.72;
    float reach = 1.0 - smoothstep(mix(0.35, 0.96, min(1.0, progress * 3.2)), 1.0, r);
    float flicker = 0.80 + 0.20 * sin(time * 42.0 + r * 9.0);
    float vein = clamp((crack + sub) * reach, 0.0, 1.0);
    float halo = exp(-r * r * 3.6) * 0.78;
    vec3 lava = mix(vec3(1.0, 0.14, 0.06), vec3(1.0, 0.78, 0.28), clamp(vein * 0.8 + halo * 0.7, 0.0, 1.0));
    lava = mix(lava, vec3(1.0, 0.97, 0.88), pow(vein, 3.0) * 0.65);
    float alpha = (vein * 1.05 + halo * 0.65) * fade * flicker * (1.0 - smoothstep(0.84, 1.0, r));
    return vec4(lava, clamp(alpha * color.a * intensity, 0.0, 1.0));
}
