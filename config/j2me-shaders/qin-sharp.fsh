// Clean pixels: every game pixel keeps one flat colour, and only the screen pixel that
// falls on a border is mixed. Without it 240 -> 640 gives columns of 2 and 3 pixels.
// Needs ScreenFilter=true (the mix is done by the texture unit). MIT, qin-f22pro-toolkit.
precision highp float;
uniform sampler2D sampler0;
uniform vec2 u_texelDelta;
uniform vec2 u_pixelDelta;
varying highp vec2 v_texcoord0;
void main() {
    vec2 scale = max(u_texelDelta / u_pixelDelta, vec2(1.0));
    vec2 p = v_texcoord0 / u_texelDelta;
    vec2 f = fract(p) - 0.5;
    vec2 flat_ = 0.5 - 0.5 / scale;
    vec2 q = floor(p) + 0.5 + (f - clamp(f, -flat_, flat_)) * scale;
    gl_FragColor = texture2D(sampler0, q * u_texelDelta);
}
