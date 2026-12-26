#version 440
// One card of the wallpaper picker (WallPicker.qml): the picture cropped to fill it, round corners with soft edges, a color
// while the picture is still read, darker the farther it is. All in one go: no layer and no mask over the whole screen.
// Build: qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o wallcard.frag.qsb wallcard.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float rad;          // round corners, px
    vec2 size;          // the card, px
    vec2 sc;            // the part of the picture that is seen
    float show;         // 0: only the color, 1: the picture
    float dim;          // 0 .. 1 black over it
    vec4 base;
};
layout(binding = 1) uniform sampler2D source;

void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * size;
    vec2 q = abs(p) - size * 0.5 + rad;
    float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - rad;
    float aa = max(fwidth(d), 0.0001);
    float m = clamp(0.5 - d / aa, 0.0, 1.0);
    vec4 b = vec4(base.rgb * base.a, base.a);
    vec4 t = texture(source, 0.5 + (qt_TexCoord0 - 0.5) * sc);
    vec4 c = mix(b, t + b * (1.0 - t.a), show);
    c.rgb *= 1.0 - dim;
    fragColor = c * (m * qt_Opacity);
}
