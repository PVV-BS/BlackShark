#version 300 es
layout (location = 0) in mat4 MVP;
layout (location = 4) in vec3 a_position;
layout (location = 5) in vec2 a_texCoord;

out vec2 v_texCoord;

void main()
{
    gl_Position = MVP * vec4(a_position, 1.0);
    v_texCoord = a_texCoord;
}
