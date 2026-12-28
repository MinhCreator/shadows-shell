#version 440
// V9.6.1: the way out (Bye.qml): a black hole opens in the middle of the desktop and pulls it in, picture and all. Then it closes,
// with a last spark, and it is dark.
// Build: qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o hole.frag.qsb hole.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;            // 0 .. 1
    float asp;          // width / height
    float pic;          // 1: there is a picture of the desktop, 0: only the dark comes
    vec4 glow;          // your theme's color
};
layout(binding = 1) uniform sampler2D source;

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
// the ring of fire: x along it, y how far out; it turns, faster inside
float fire(vec2 d, float turn) {
    float r = length(d), a = atan(d.y, d.x);
    float s = a + turn * 7.0 / (0.35 + r * 5.0);
    vec2 q = vec2(cos(s), sin(s));
    return 0.45 + 0.75 * noise(q * 2.6 + r * 26.0) + 0.45 * noise(q * 7.0 + r * 60.0 + 3.0) - 0.35;
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 d = vec2((uv.x - 0.5) * asp, uv.y - 0.5);
    float r = length(d), far = length(vec2(asp, 1.0)) * 0.5;
    float open = smoothstep(0.0, 0.34, t), shut = smoothstep(0.82, 0.97, t);
    float size = 1.42 * open * (1.0 - shut * shut);                            // the hole itself
    float rh = 0.092 * size;
    // what was there runs in like water: what is swallowed is an area, so it gets faster in the middle and never tears
    float g = pow(smoothstep(0.08, 0.92, t), 1.8);
    float q = g * far * far * 1.30;
    float R = sqrt(r * r + q);
    float turn = (2.6 * pow(t, 1.6) + 3.4 * g) * (0.10 / (r + 0.10)) + g * 1.1 * exp(-r * 1.4);
    float a = atan(d.y, d.x) - turn;
    // light bends around the hole
    R -= rh * rh * 1.15 / max(r, rh * 0.6);
    vec2 s = vec2(cos(a), sin(a)) * R;
    vec2 su = vec2(s.x / asp, s.y) + 0.5;
    vec3 col = vec3(0.0);
    vec2 e = min(su, 1.0 - su);
    float inside = smoothstep(-0.002, 0.004, min(e.x, e.y));
    if (pic > 0.5) {
        // near the hole it is drawn out: a few looks along the way in, so it streaks
        vec2 dir = normalize(s + 1e-5) * (0.010 + 0.05 * g) * exp(-r * 3.0) / vec2(asp, 1.0);
        for (int i = 0; i < 6; i++) col += texture(source, clamp(su + dir * (float(i) - 2.5) * 0.4, 0.0, 1.0)).rgb;
        col /= 6.0;
    }
    float al = mix(smoothstep(0.0, 0.75, t), inside, pic);
    col *= inside;
    // it glows as it falls, and gets darker toward the end
    col = mix(col, col * mix(vec3(1.0), glow.rgb * 1.5, 0.55), g * exp(-r * 2.2));
    col *= 1.0 - 0.55 * smoothstep(0.35, 0.8, t);
    col *= mix(1.0, smoothstep(rh * 0.96, rh * 2.6 + 0.0001, r), open);
    // a few stars where the desktop is gone
    vec2 c = d * 46.0; vec2 id = floor(c); float h = hash(id);
    vec2 so = fract(c) - 0.25 - 0.5 * vec2(hash(id + 7.1), hash(id + 13.7));
    float star = step(0.90, h) * exp(-dot(so, so) * mix(500.0, 130.0, hash(id + 5.0))) * (0.4 + 0.6 * hash(id + 3.0));
    col += vec3(0.8, 0.88, 1.0) * star * (1.0 - inside * pic) * smoothstep(0.3, 0.6, t) * (1.0 - shut) * smoothstep(rh, rh * 2.0 + 0.0001, r) * 0.8;
    // the fire
    vec3 hot = mix(vec3(1.0, 0.95, 0.88), glow.rgb, 0.25), warm = mix(glow.rgb * glow.rgb * 1.2, vec3(1.0, 0.55, 0.25), 0.24);
    float on = smoothstep(0.06, 0.34, t) * (1.0 - smoothstep(0.86, 0.97, t));
    if (size > 0.002) {
        float k = 1.0 / size, spin = t * 5.0;
        // a ring close around it: the light that is bent over and under it
        float ring = r * k, w = ring - 0.112;
        float halo = exp(-w * w * 9000.0) * 1.05 + exp(-abs(w) * 24.0) * 0.40 * step(0.0, w + 0.02);
        halo *= 0.55 + 0.45 * fire(d * k * 1.6, spin);
        col += mix(warm, hot, exp(-w * w * 9000.0) * 0.8) * halo * on;
        // the disk, seen from a little above, tilted
        float ct = cos(-0.16), st = sin(-0.16);
        vec2 p = vec2(ct * d.x - st * d.y, st * d.x + ct * d.y) * k;
        vec2 f = vec2(p.x, p.y / 0.20); float fr = length(f);
        float band = smoothstep(0.125, 0.165, fr) * exp(-(fr - 0.16) * 7.5);
        float look = band * fire(f, spin) * (1.0 + 0.75 * (-p.x / max(fr, 0.01)));                // the side that comes to you is brighter
        // its front goes over the hole, its back is hidden by it
        float front = smoothstep(-0.004, 0.004, p.y), hide = smoothstep(0.088, 0.096, length(p));
        look *= mix(hide, 1.0, front);
        col += mix(warm * 1.15, hot, clamp(band * band * 0.8, 0.0, 1.0)) * look * 1.6 * on;
    }
    // the last spark, and a line of light
    float sp = smoothstep(0.85, 0.925, t) * (1.0 - smoothstep(0.925, 1.0, t));
    col += hot * sp * (exp(-r * 44.0) * 1.7 + exp(-abs(d.y) * 330.0) * exp(-abs(d.x) * 5.0) * 0.8 + exp(-r * 8.0) * 0.12);
    float dark = smoothstep(0.3, 0.7, t);
    al = max(max(al, dark), clamp(max(col.r, max(col.g, col.b)), 0.0, 1.0));
    al = mix(al, 1.0, pic);
    col *= 1.0 - smoothstep(0.985, 1.0, t);
    fragColor = vec4(min(col, vec3(1.0)) * 1.0, al) * qt_Opacity;
}
