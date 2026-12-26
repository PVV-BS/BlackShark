uniform mat4 MVP; 
uniform vec2 halfSize;
uniform vec2 texCoordPoint;
uniform vec2 texCoordHalfSize;
uniform vec2 OFFSET_DIR[4];

attribute float a_vertexIndex;

varying vec2 v_texCoord;

void main()
{
    int idx = int(a_vertexIndex);
    gl_Position = MVP * vec4(halfSize*OFFSET_DIR[idx], 0.0, 1.0);
    v_texCoord = texCoordPoint + texCoordHalfSize*OFFSET_DIR[idx];
}
