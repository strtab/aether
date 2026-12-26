// To build:
// qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -o bloom.frag.qsb bloom.frag
#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 glowColor;
    vec2 texelSize;     // vec2(1.0 / width, 1.0 / height)
    float radius;       // Spread multiplier
    float intensity;    // Bloom brightness
} ubuf;

layout(binding = 1) uniform sampler2D source;

void main() {
    vec4 base = texture(source, qt_TexCoord0);
    vec4 blur = vec4(0.0);
    float totalWeight = 0.0;

    // 9x9 Gaussian-weighted kernel sample
    for (int x = -4; x <= 4; ++x) {
        for (int y = -4; y <= 4; ++y) {
            vec2 offset = vec2(float(x), float(y)) * ubuf.texelSize * ubuf.radius;
            float weight = exp(-float(x*x + y*y) / 8.0);
            blur += texture(source, qt_TexCoord0 + offset) * weight;
            totalWeight += weight;
        }
    }
    blur /= totalWeight;

    // Tint the blurred alpha halo and add it over the sharp text
    vec3 bloom = ubuf.glowColor.rgb * blur.a * ubuf.intensity;
    float outAlpha = max(base.a, blur.a * ubuf.glowColor.a);
    vec3 outColor = base.rgb + bloom * (1.0 - base.a * 0.5);

    fragColor = vec4(outColor, outAlpha) * ubuf.qt_Opacity;
}
