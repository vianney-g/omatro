#version 440

// Integer overflow: the whole screen glitches. Horizontal bands slide aside
// at random (drawn again from `seed` at each frame) and the colours split,
// both as far as `amount` (0 to 1) says.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float amount;
    float seed;
};

layout(binding = 1) uniform sampler2D source;

float hash(float n) {
    return fract(sin(n) * 43758.5453);
}

void main() {
    vec2 uv = qt_TexCoord0;
    float band = floor(uv.y * (12.0 + 24.0 * hash(seed)));
    float h = hash(band * 1.31 + seed);
    if (h > 0.65)
        uv.x = clamp(uv.x + (hash(band * 1.7 + seed) - 0.5) * 0.15 * amount, 0.0, 1.0);
    float split = 0.01 * amount * (0.5 + h);
    vec4 c = texture(source, uv);
    vec4 r = texture(source, vec2(clamp(uv.x + split, 0.0, 1.0), uv.y));
    vec4 b = texture(source, vec2(clamp(uv.x - split, 0.0, 1.0), uv.y));
    fragColor = vec4(r.r, c.g, b.b, max(c.a, max(r.a, b.a))) * qt_Opacity;
}
