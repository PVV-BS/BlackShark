precision mediump float;

uniform sampler2D s_texture;
uniform float Opacity;

varying vec2 v_texCoord;

void main()
{
    gl_FragColor = texture2D(s_texture, v_texCoord);
    gl_FragColor.a = gl_FragColor.a * Opacity;
}