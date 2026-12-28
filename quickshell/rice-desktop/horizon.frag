#version 440
// V9.8.0: the scene "Horizon" (SceneHorizon.qml): a black hole stands still over your wallpaper and bends its light. It can go on for
// hours: the ring of fire is two pictures that take turns, so it never winds itself up (hole.frag is made for two seconds).
// Build: qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o horizon.frag.qsb horizon.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;            // seconds
    float asp;          // width / height
    float size;         // 1: its radius is a tenth of the height
    float pulse;        // 0 .. 1: it just swallowed something
    float dim;          // how bright the wallpaper is
    float pic;          // 1: there is a wallpaper
    vec2 mid;           // where it is, 0 .. 1
    vec4 glow;          // your theme's color
    vec4 base;          // the color behind it all without a wallpaper
};
layout(binding = 1) uniform sampler2D source;

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float look1(float r, float a, float ph, float seed) {
    float s = a + (ph - 0.5) * 5.0 / (0.35 + r * 5.0);
    vec2 q = vec2(cos(s), sin(s));
    return 0.10 + 0.75 * noise(q * 2.6 + r * 26.0 + seed) + 0.45 * noise(q * 7.0 + r * 60.0 + seed * 1.7);
}
float fire(vec2 d) {
    float r = length(d), a = atan(d.y, d.x) + t * 0.42;
    float p0 = fract(t * 0.11), p1 = fract(t * 0.11 + 0.5);
    float w = abs(2.0 * p0 - 1.0);
    return mix(look1(r, a, p0, 3.0), look1(r, a, p1, 11.0), w);
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 d = vec2((uv.x - mid.x) * asp, uv.y - mid.y);
    float r = max(length(d), 1e-4), rh = 0.1 * size;
    vec2 dir = d / r;
    // the light bends around it: close to it you see what is behind it, turned over
    float E = rh * 1.75;
    float R = r - E * E / r;
    vec2 p = dir * R;
    float tw = 0.5 * exp(-r / (rh * 2.6 + 1e-4));
    p = vec2(cos(tw) * p.x - sin(tw) * p.y, sin(tw) * p.x + cos(tw) * p.y);
    vec2 su = vec2(p.x / asp, p.y) + mid;
    su = abs(mod(su + 1.0, 2.0) - 1.0);                       // past an edge the picture is mirrored, so nothing is empty
    vec3 col = mix(base.rgb, texture(source, su).rgb, pic) * dim;
    // darker the nearer, a breath of your color far out
    col *= mix(0.25, 1.0, smoothstep(rh * 1.2, rh * 5.0, r));
    col += glow.rgb * 0.10 * exp(-r * 2.6);
    col *= smoothstep(rh * 0.985, rh * 1.03, r);

    vec3 hot = mix(vec3(1.0, 0.95, 0.88), glow.rgb, 0.22), warm = mix(glow.rgb * glow.rgb * 1.25, vec3(1.0, 0.55, 0.25), 0.26);
    float k = 0.092 / max(rh, 1e-4);
    // the ring close around it
    float w = r * k - 0.112;
    float sharp = exp(-w * w * 9000.0);
    float halo = sharp * 1.05 + exp(-abs(w) * (24.0 - 9.0 * pulse)) * (0.40 + 0.5 * pulse) * step(0.0, w + 0.02);
    halo *= 0.6 + 0.4 * fire(d * k * 1.6);
    col += mix(warm, hot, sharp * 0.8) * halo;
    // the disk, seen from a little above
    float ct = cos(-0.16), st = sin(-0.16);
    vec2 q = vec2(ct * d.x - st * d.y, st * d.x + ct * d.y) * k;
    vec2 f = vec2(q.x, q.y / 0.20); float fr = length(f);
    float band = smoothstep(0.125, 0.165, fr) * exp(-(fr - 0.16) * (7.5 - 2.0 * pulse));
    float look = band * fire(f) * (1.0 + 0.75 * (-q.x / max(fr, 0.01))) * (1.0 + 0.7 * pulse);
    float front = smoothstep(-0.004, 0.004, q.y), hide = smoothstep(0.088, 0.096, length(q));
    look *= mix(hide, 1.0, front);
    col += mix(warm * 1.15, hot, clamp(band * band * 0.8, 0.0, 1.0)) * look * 1.6;
    // a little noise, so the dark parts have no steps
    col += (hash(uv * 917.0 + fract(t)) - 0.5) / 255.0;
    fragColor = vec4(clamp(col, 0.0, 1.0), 1.0) * qt_Opacity;
}
