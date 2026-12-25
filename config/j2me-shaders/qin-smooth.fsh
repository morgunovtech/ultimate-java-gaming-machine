// Smooth outlines: where two neighbours of a game pixel agree and it does not, the corner
// between them is cut at 45 degrees, so staircases become lines. Each screen pixel is the
// mean of four points, which also evens out the uneven 240 -> 640 scale.
// Needs ScreenFilter=false. MIT, qin-f22pro-toolkit.
precision highp float;
uniform sampler2D sampler0;
uniform vec2 u_texelDelta;
uniform vec2 u_pixelDelta;
varying highp vec2 v_texcoord0;

float diff(vec3 a, vec3 b) {
    vec3 d = abs(a - b);
    return max(d.r, max(d.g, d.b));
}

vec3 at(vec2 p) {
    vec2 c = floor(p) + 0.5;
    vec2 f = p - c;
    vec2 s = vec2(f.x < 0.0 ? -1.0 : 1.0, f.y < 0.0 ? -1.0 : 1.0);
    vec3 C = texture2D(sampler0, c * u_texelDelta).rgb;
    if (abs(f.x) + abs(f.y) <= 0.5) return C;
    vec3 H = texture2D(sampler0, (c + vec2(s.x, 0.0)) * u_texelDelta).rgb;
    vec3 V = texture2D(sampler0, (c + vec2(0.0, s.y)) * u_texelDelta).rgb;
    if (diff(H, V) > 0.06 || diff(H, C) < 0.1) return C;
    // A thin line or a lone dot is kept: both opposite neighbours must not match the cut.
    vec3 h = texture2D(sampler0, (c - vec2(s.x, 0.0)) * u_texelDelta).rgb;
    vec3 v = texture2D(sampler0, (c - vec2(0.0, s.y)) * u_texelDelta).rgb;
    if (diff(h, V) < 0.06 || diff(v, H) < 0.06) return C;
    return 0.5 * (H + V);
}

void main() {
    vec2 p = v_texcoord0 / u_texelDelta;
    vec2 o = 0.25 * u_pixelDelta / u_texelDelta;
    vec3 sum = at(p + vec2(-o.x, -o.y)) + at(p + vec2(o.x, -o.y)) + at(p + vec2(-o.x, o.y)) + at(p + o);
    gl_FragColor = vec4(0.25 * sum, 1.0);
}
