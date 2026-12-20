// To build:
// qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -o squircle.frag.qsb squircle.frag
#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 uSize;
    float uRadius;
    float uPower;       // ~4.0 - 5.0 mimics macOS continuous corners
    float uBorderWidth;
    vec4 uBorderColor;
    vec4 uBgColor;
} ubuf;

layout(binding = 1) uniform sampler2D source;

// Superellipse (squircle) signed distance function
float sdSquircleBox(vec2 p, vec2 b, float r, float n) {
    vec2 q = abs(p) - b + r;
    vec2 c = max(q, vec2(0.0));
    float dist = pow(pow(c.x, n) + pow(c.y, n), 1.0 / n);
    return min(max(q.x, q.y), 0.0) + dist - r;
}

// Convert straight (non-premultiplied) color to premultiplied
vec4 premul(vec4 c) {
    return vec4(c.rgb * c.a, c.a);
}

void main() {
    vec2 pixelPos = (qt_TexCoord0 - 0.5) * ubuf.uSize;
    vec2 halfSize = ubuf.uSize * 0.5;
    float r = min(ubuf.uRadius, min(halfSize.x, halfSize.y));

    float d = sdSquircleBox(pixelPos, halfSize, r, ubuf.uPower);

    // Anti-aliased masks for outer edge and inner border edge
    float outerAlpha = 1.0 - smoothstep(-0.75, 0.75, d);
    float innerAlpha = 1.0 - smoothstep(-ubuf.uBorderWidth - 0.75,
                                        -ubuf.uBorderWidth + 0.75, d);

    // Child content from ShaderEffectSource is already premultiplied
    vec4 content = texture(source, qt_TexCoord0);

    // Background (straight alpha) -> premultiplied, content composited over it
    vec4 bg = premul(ubuf.uBgColor);
    vec4 fill = content + bg * (1.0 - content.a);

    // Border (straight alpha) -> premultiplied
    vec4 border = premul(ubuf.uBorderColor);

    // Blend border and fill, then clip by the outer shape.
    // Every channel is scaled, so the result stays premultiplied.
    vec4 finalColor = mix(border, fill, innerAlpha) * outerAlpha;

    fragColor = finalColor * ubuf.qt_Opacity;
}
