// Qin F22 Pro filters for J2ME Loader. MIT, from qin-f22pro-toolkit.
attribute vec4 a_position;
attribute vec2 a_texcoord0;
varying highp vec2 v_texcoord0;
void main() {
    gl_Position = a_position;
    v_texcoord0 = a_texcoord0;
}
