#version 300 es
precision mediump float;

uniform sampler2D s_texture;

in vec2 v_texCoord;   // relative texture rect

out vec4 fragColor;

void main()
{
    vec4 color = texture(s_texture, v_texCoord);
    if (color.a == 0.0) {
        discard;   // the fragment is not written in color or depth buffers
    }    
    fragColor = color;
}