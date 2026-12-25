// The look of an old phone screen: clean pixels with a faint dark grid between them.
// u_setting.x is the strength of the grid. Needs ScreenFilter=true. MIT, qin-f22pro-toolkit.
precision highp float;
uniform sampler2D sampler0;
uniform vec2 u_texelDelta;
uniform vec2 u_pixelDelta;
uniform vec4 u_setting;
varying highp vec2 v_texcoord0;
void main() {
    vec2 scale = max(u_texelDelta / u_pixelDelta, vec2(1.0));
    vec2 p = v_texcoord0 / u_texelDelta;
    vec2 f = fract(p) - 0.5;
    vec2 flat_ = 0.5 - 0.5 / scale;
    vec2 q = floor(p) + 0.5 + (f - clamp(f, -flat_, flat_)) * scale;
    // How much of this screen pixel lies on the grid line, so that uneven columns look even.
    vec2 g = clamp((abs(f) - 0.5) * scale + 1.0, 0.0, 1.0);
    gl_FragColor = vec4(texture2D(sampler0, q * u_texelDelta).rgb * (1.0 - u_setting.x * max(g.x, g.y)), 1.0);
}
