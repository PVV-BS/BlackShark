#version 300 es
layout (location = 0) in mat4 MVP;
layout (location = 4) in vec2 a_halfSize;
layout (location = 5) in vec2 a_texCoordPoint;
layout (location = 6) in vec2 a_texCoordHalfSize;

out vec2 v_texCoord;

const vec2 OFFSET_DIR[4] = vec2[](
    vec2(-1.0, -1.0),
    vec2(1.0, -1.0),
    vec2(1.0, 1.0),
    vec2(-1.0, 1.0)
);

void main()
{
    gl_Position = MVP * vec4(a_halfSize*OFFSET_DIR[gl_VertexID], 0.0, 1.0);
    v_texCoord = a_texCoordPoint + a_texCoordHalfSize*OFFSET_DIR[gl_VertexID];
}
