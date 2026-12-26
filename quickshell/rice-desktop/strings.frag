#version 440
// V9.1.7: the music as four strings that are plucked by it (Strings.qml): the low notes swing the long one, the high ones the
// quick one. Quiet, they lie on each other as one thin line. Drawn by the graphics card alone.
// Build: qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o strings.frag.qsb strings.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float ph;           // how far they have swung
    vec2 res;           // the size in pixels
    vec4 lv;            // how loud: bass, low, middle, high (0 .. 1)
    vec4 ca;            // the colors, from the bass to the high notes
    vec4 cb;
    float thick;        // of a string, in pixels
    float fill;         // how strong the light between a string and the middle is
    float many;         // more waves on a long one
    float ends;         // how far out the strings swing: small, they start right at their ends
    float shine;        // the glow round them
};

float swing(float x, float k, float s, float o) {
    return 0.72 * sin(6.2832 * (k * x) + ph * s + o) + 0.28 * sin(6.2832 * (k * 2.3 * x) - ph * s * 1.37 + o * 2.1);
}

void main() {
    vec2 uv = qt_TexCoord0;
    float x = uv.x, y = (uv.y - 0.5) * res.y, H = res.y * 0.5 - thick;
    float env = pow(max(0.0, sin(3.14159 * x)), ends);
    float soft = smoothstep(0.0, 0.1, x) * smoothstep(0.0, 0.1, 1.0 - x);
    vec3 col = vec3(0.0);
    float a = 0.0;
    for (int i = 0; i < 4; i++) {
        float n = float(i);
        float amp = i == 0 ? lv.x : i == 1 ? lv.y : i == 2 ? lv.z : lv.w;
        float k = (0.9 + n * 0.62) * many, s = 1.0 + n * 0.35, o = n * 1.9;
        float h = env * H * amp * (1.0 - 0.13 * n);
        float w = swing(x, k, s, o) * h;
        // how steep it is here, so it is equally thick everywhere
        float d1 = (swing(x + 0.002, k, s, o) * h - w) / (0.002 * res.x);
        float d = abs(y - w) / sqrt(1.0 + d1 * d1);
        float line = 1.0 - smoothstep(thick * 0.5 - 0.6, thick * 0.5 + 0.6, d);
        float glow = exp(-d / (thick * 2.2)) * shine * (0.35 + amp);
        float body = step(0.0, w * y) * (1.0 - smoothstep(0.0, 1.0, abs(y) - abs(w))) * fill * smoothstep(0.0, 0.1, amp) * min(1.0, abs(y) / max(1.0, abs(w)));
        vec3 c = mix(ca.rgb, cb.rgb, n / 3.0);
        float m = clamp(line * (0.95 - 0.12 * n) + glow + body, 0.0, 1.0) * soft;
        // they lie over each other and get brighter where they cross
        col = col + c * m * (1.0 - a * 0.55);
        a = a + m * (1.0 - a);
    }
    col = min(col, vec3(a));
    fragColor = vec4(col, a) * qt_Opacity;
}
