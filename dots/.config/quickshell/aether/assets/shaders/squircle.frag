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
    float uPower;
    float uBorderWidth;       // outer ring width
    float uInnerBorderWidth;  // inner ring width
    float uBorderGap;         // gap between rings (shows fill)
    vec4 uBorderColor;        // outer ring, straight alpha
    vec4 uInnerBorderColor;   // inner ring, straight alpha
    vec4 uBgColor;            // straight alpha
} ubuf;

layout(binding = 1) uniform sampler2D source;

float sdSquircleBox(vec2 p, vec2 b, float r, float n) {
    vec2 q = abs(p) - b + r;
    vec2 c = max(q, vec2(0.0));
    float dist = pow(pow(c.x, n) + pow(c.y, n), 1.0 / n);
    return min(max(q.x, q.y), 0.0) + dist - r;
}

vec4 premul(vec4 c) {
    return vec4(c.rgb * c.a, c.a);
}

// Anti-aliased coverage of the region where d < edge
float cover(float d, float edge) {
    return 1.0 - smoothstep(edge - 0.75, edge + 0.75, d);
}

void main() {
    vec2 pixelPos = (qt_TexCoord0 - 0.5) * ubuf.uSize;
    vec2 halfSize = ubuf.uSize * 0.5;
    float r = min(ubuf.uRadius, min(halfSize.x, halfSize.y));

    float d = sdSquircleBox(pixelPos, halfSize, r, ubuf.uPower);

    // Ring boundaries (distance goes negative towards the center)
    float e1 = -ubuf.uBorderWidth;                          // end of outer ring
    float e2 = e1 - ubuf.uBorderGap;                        // start of inner ring
    float e3 = e2 - ubuf.uInnerBorderWidth;                 // end of inner ring

    float outerAlpha = cover(d, 0.0);
    float inOuter    = cover(d, e1);
    float inGap      = cover(d, e2);
    float inInner    = cover(d, e3);

    vec4 content = texture(source, qt_TexCoord0);   // already premultiplied
    vec4 bg = premul(ubuf.uBgColor);
    vec4 fill = content + bg * (1.0 - content.a);

    vec4 outerRing = premul(ubuf.uBorderColor);
    vec4 innerRing = premul(ubuf.uInnerBorderColor);

    // Layer from the outside in; every channel stays premultiplied
    vec4 col = outerRing;
    col = mix(col, fill, inOuter);      // gap area shows the fill
    col = mix(col, innerRing, inGap);   // inner ring
    col = mix(col, fill, inInner);      // interior

    fragColor = col * outerAlpha * ubuf.qt_Opacity;
}
