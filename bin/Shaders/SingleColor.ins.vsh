#version 300 es
layout (location = 0) in mat4 MVP;
layout (location = 4) in vec3 a_position;
layout (location = 5) in vec4 a_Color;

out vec4 inColor;

void main()
{
    gl_Position = MVP * vec4(a_position, 1.0);
    inColor = a_Color;
}