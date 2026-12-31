{
-- Begin License block --

  Copyright (C) 2019-2022 Pavlov V.V. (PVV)

  "Black Shark Graphics Engine" for Delphi and Lazarus (named
"Library" in the file "License(LGPL).txt" included in this distribution).
The Library is free software.

  Last revised December, 2026

  This file is part of "Black Shark Graphics Engine", and may only be
used, modified, and distributed under the terms of the project license
"License(LGPL).txt". By continuing to use, modify, this
file you indicate that you have read the license and understand and
accept it fully.

  "Black Shark Graphics Engine" is distributed in the hope that it will be
useful, but WITHOUT ANY WARRANTY; without even the implied
warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.

-- End License block --
}

unit bs.shader.intf;

{$I BlackSharkCfg.inc}

interface

uses
    bs.basetypes
  {$ifdef ultibo}
  , gles20
  {$else}
  , bs.gl.es
  {$endif}
  ;

type
  TTypeShader = (tsVertex, tsFragment);
  TShaderTypeLocations = (slNone, slUniform, slVertexAttribute, slVarying, slInstanceAttribute);

  TShaderBaseTypes = (stNone,
    stVoid, stBool, stInt, stUInt, stFloat, stDouble,
    stVec2, stVec3, stVec4,
    stDVec2, stDVec3, stDVec4,
    stIVec2, stIVec3, stIVec4,
    stUVec2, stUVec3, stUVec4,
    stBVec2, stBVec3, stBVec4,
    stMat2, stMat3, stMat4,
    stMat2x3, stMat2x4,
    stMat3x2, stMat3x4,
    stMat4x2, stMat4x3,
    stDMat2, stDMat3, stDMat4,
    stDMat2x3, stDMat2x4,
    stDMat3x2, stDMat3x4,
    stDMat4x2, stDMat4x3,
    stSampler2D,
    stStruct,
    stArray
    );

  TShaderTypeContent = record
    GLPrimitieType: GLenum;
    PrimitiveSize: GLByte;
    VectorSize: GLInt;
    VectorsCount: GLInt;
  end;

  PShaderParametr = ^TShaderParametr;
  TShaderParametr = record
    Name: AnsiString;
    Location: GLInt;
    DataTypeGL: GLUint;
    ParametrType: TShaderBaseTypes;
    MicroProgramm: AnsiString;
    AutoLink: boolean;
    TypeShader: TTypeShader;
    TypeLocation: TShaderTypeLocations;
    //Tag: NativeInt;
    class operator Add(a, b: TShaderParametr): TShaderParametr;
    class operator Subtract(a, b: TShaderParametr): TShaderParametr;
    class operator Multiply(a, b: TShaderParametr): TShaderParametr;
    class operator Divide(a, b: TShaderParametr): TShaderParametr;
    class operator Implicit(a: TShaderParametr): AnsiString;
  end;

  IBlackSharkShader = interface
    ['{A8F3C2E1-4B5D-4A7C-9E3F-1D2B6A8C4E7F}']
    function GetDefaultName: string;
    function GetName: string;
    function GetInstancedObjectShaderClass: TClass;
    function GetLoadShader: boolean;
    function GetClassType: TClass;
    function GetProgramID: GLint;
    function GetVertexComponentLocations(Index: TVertexComponent): GLInt;
    function GetVertexComponentTypes(Index: TVertexComponent): GLUInt;
    function GetUniform(const NameUniform: AnsiString): PShaderParametr;
    function GetAttribute(const NameAttribute: AnsiString): PShaderParametr;
    function GetCountInstanceAttributes: int32;
    function GetInstanceAttribute(Index: int32): PShaderParametr;
    function GetMVPasUniform: boolean;
    procedure UseProgram(AEnableAttrib: boolean);
    property Name: string read GetName;
    property DefaultName: string read GetDefaultName;
    property ClassType: TClass read GetClassType;
    property LoadShader: boolean read GetLoadShader;
    property ProgramID: GLint read GetProgramID;
    property VertexComponentLocations[index: TVertexComponent]: GLInt read GetVertexComponentLocations;
    property VertexComponentTypes[index: TVertexComponent]: GLUInt read GetVertexComponentTypes;
    property Uniform[const NameUniform: AnsiString]: PShaderParametr read GetUniform;
    property Attribute[const NameAttribute: AnsiString]: PShaderParametr read GetAttribute;
    property InstanceAttribute[Index: int32]: PShaderParametr read GetInstanceAttribute;
    property CountInstanceAttributes: int32 read GetCountInstanceAttributes;
    property MVPasUniform: boolean read GetMVPasUniform;
  end;

const
  // TODO: Check Syntax according specification
  SHADER_BASE_TYPES_SYNTAX: array[TShaderBaseTypes] of AnsiString = ( 'NAN',
    'void', 'bool', 'int', 'uint', 'float', 'double',
    'vec2', 'vec3', 'vec4',
    'dvec2', 'dvec3', 'dvec4',
    'ivec2', 'ivec3', 'ivec4',
    'uvec2', 'uvec3', 'uvec4',
    'bvec2', 'bvec3', 'bvec4',
    'mat2', 'mat3', 'mat4',
    'mat2x3', 'mat2x4',
    'mat3x2', 'mat3x4',
    'mat4x2', 'mat4x3',
    'dmat2', 'dmat3', 'dmat4',
    'dmat2x3', 'dmat2x4',
    'dmat3x2', 'dmat3x4',
    'dmat4x2', 'dmat4x3',
    'sampler2D',
    'struct',
    'array'
  );

  SHADER_TYPE_CONTENT: array[TShaderBaseTypes] of TShaderTypeContent = (
    (GLPrimitieType: 0; PrimitiveSize: 0; VectorSize: 0; VectorsCount: 0), // NAN
    (GLPrimitieType: 0; PrimitiveSize: 0; VectorSize: 0; VectorsCount: 0), // void
    (GLPrimitieType: GL_BOOL; PrimitiveSize: 1; VectorSize: 1; VectorsCount: 1), // bool
    (GLPrimitieType: GL_INT; PrimitiveSize: 4; VectorSize: 1; VectorsCount: 1), // int
    (GLPrimitieType: GL_UNSIGNED_INT; PrimitiveSize: 4; VectorSize: 1; VectorsCount: 1), // uint
    (GLPrimitieType: GL_FLOAT; PrimitiveSize: 4; VectorSize: 1; VectorsCount: 1), // float
    (GLPrimitieType: 0; PrimitiveSize: 8; VectorSize: 1; VectorsCount: 1), // double ???
    (GLPrimitieType: GL_FLOAT; PrimitiveSize: 4; VectorSize: 2; VectorsCount: 1), // vec2
    (GLPrimitieType: GL_FLOAT; PrimitiveSize: 4; VectorSize: 3; VectorsCount: 1), // vec3
    (GLPrimitieType: GL_FLOAT; PrimitiveSize: 4; VectorSize: 4; VectorsCount: 1), // vec4
    (GLPrimitieType: 0; PrimitiveSize: 8; VectorSize: 2; VectorsCount: 1), // dvec2 ???
    (GLPrimitieType: 0; PrimitiveSize: 8; VectorSize: 2; VectorsCount: 1), // dvec3 ???
    (GLPrimitieType: 0; PrimitiveSize: 8; VectorSize: 4; VectorsCount: 1), // dvec4 ???
    (GLPrimitieType: GL_INT; PrimitiveSize: 4; VectorSize: 2; VectorsCount: 1), // ivec2
    (GLPrimitieType: GL_INT; PrimitiveSize: 4; VectorSize: 3; VectorsCount: 1), // ivec3
    (GLPrimitieType: GL_INT; PrimitiveSize: 4; VectorSize: 4; VectorsCount: 1), // ivec4
    (GLPrimitieType: GL_UNSIGNED_INT; PrimitiveSize: 4; VectorSize: 2; VectorsCount: 1), // uvec2
    (GLPrimitieType: GL_UNSIGNED_INT; PrimitiveSize: 4; VectorSize: 3; VectorsCount: 1), // uvec3
    (GLPrimitieType: GL_UNSIGNED_INT; PrimitiveSize: 4; VectorSize: 4; VectorsCount: 1), // uvec4
    (GLPrimitieType: GL_BYTE; PrimitiveSize: 1; VectorSize: 2; VectorsCount: 1), // bvec2
    (GLPrimitieType: GL_BYTE; PrimitiveSize: 1; VectorSize: 3; VectorsCount: 1), // bvec3
    (GLPrimitieType: GL_BYTE; PrimitiveSize: 1; VectorSize: 4; VectorsCount: 1), // bvec4
    (GLPrimitieType: GL_FLOAT; PrimitiveSize: 4; VectorSize: 2; VectorsCount: 2), // mat2
    (GLPrimitieType: GL_FLOAT; PrimitiveSize: 4; VectorSize: 3; VectorsCount: 3), // mat3
    (GLPrimitieType: GL_FLOAT; PrimitiveSize: 4; VectorSize: 4; VectorsCount: 4), // mat4
    (GLPrimitieType: GL_FLOAT; PrimitiveSize: 4; VectorSize: 2; VectorsCount: 3), // mat2x3
    (GLPrimitieType: GL_FLOAT; PrimitiveSize: 4; VectorSize: 2; VectorsCount: 4), // mat2x4
    (GLPrimitieType: GL_FLOAT; PrimitiveSize: 4; VectorSize: 3; VectorsCount: 2), // mat3x2
    (GLPrimitieType: GL_FLOAT; PrimitiveSize: 4; VectorSize: 3; VectorsCount: 4), // mat3x4
    (GLPrimitieType: GL_FLOAT; PrimitiveSize: 4; VectorSize: 4; VectorsCount: 2), // mat4x2
    (GLPrimitieType: GL_FLOAT; PrimitiveSize: 4; VectorSize: 4; VectorsCount: 3), // mat4x3
    (GLPrimitieType: 0; PrimitiveSize: 8; VectorSize: 2; VectorsCount: 2), // dmat2
    (GLPrimitieType: 0; PrimitiveSize: 8; VectorSize: 3; VectorsCount: 3), // dmat3
    (GLPrimitieType: 0; PrimitiveSize: 8; VectorSize: 4; VectorsCount: 4), // dmat4
    (GLPrimitieType: 0; PrimitiveSize: 8; VectorSize: 2; VectorsCount: 3), // dmat2x3
    (GLPrimitieType: 0; PrimitiveSize: 8; VectorSize: 2; VectorsCount: 4), // dmat2x4
    (GLPrimitieType: 0; PrimitiveSize: 8; VectorSize: 3; VectorsCount: 2), // dmat3x2
    (GLPrimitieType: 0; PrimitiveSize: 8; VectorSize: 3; VectorsCount: 4), // dmat3x4
    (GLPrimitieType: 0; PrimitiveSize: 8; VectorSize: 4; VectorsCount: 2), // dmat4x2
    (GLPrimitieType: 0; PrimitiveSize: 8; VectorSize: 4; VectorsCount: 3), // dmat4x3
    (GLPrimitieType: 0; PrimitiveSize: 0; VectorSize: 0; VectorsCount: 0), // sampler2D
    (GLPrimitieType: 0; PrimitiveSize: 0; VectorSize: 0; VectorsCount: 0), // struct
    (GLPrimitieType: 0; PrimitiveSize: 0; VectorSize: 0; VectorsCount: 0)  // array
  );

  SHADER_TYPE_TO_GL: array[TShaderBaseTypes] of GLUint =
  (
    GL_UNSIGNED_INT,
    GL_UNSIGNED_INT, // ??? stVoid,
    GL_BOOL,
    GL_INT, GL_UNSIGNED_INT, GL_FLOAT,
    GL_FLOAT, // ??? stDouble,
    GL_FLOAT, GL_FLOAT, GL_FLOAT, // 'vec2', 'vec3', 'vec4'
    GL_FLOAT, GL_FLOAT, GL_FLOAT, // ??? 'dvec2', 'dvec3', 'dvec4'
    GL_INT, GL_INT, GL_INT, // 'ivec2', 'ivec3', 'ivec4'
    GL_UNSIGNED_INT, GL_UNSIGNED_INT, GL_UNSIGNED_INT, //stUVec2, stUVec3, stUVec4,
    GL_BYTE, GL_BYTE, GL_BYTE, //stBVec2, stBVec3, stBVec4,
    GL_FLOAT, GL_FLOAT, GL_FLOAT, //stMat2, stMat3, stMat4,
    GL_FLOAT, GL_FLOAT, //stMat2x3, stMat2x4,
    GL_FLOAT, GL_FLOAT, //stMat3x2, stMat3x4,
    GL_FLOAT, GL_FLOAT, //stMat4x2, stMat4x3,
    GL_FLOAT, GL_FLOAT, GL_FLOAT, // ??? stDMat2, stDMat3, stDMat4,
    GL_FLOAT, GL_FLOAT, // ??? stDMat2x3, stDMat2x4,
    GL_FLOAT, GL_FLOAT, // ??? stDMat3x2, stDMat3x4,
    GL_FLOAT, GL_FLOAT, // ??? stDMat4x2, stDMat4x3,
    GL_UNSIGNED_INT,    // ??? stSampler2D,
    GL_UNSIGNED_INT,    // ??? stStruct,
    GL_UNSIGNED_INT     // ??? stArray,
  );

  // when you will change it value here, change it in the file SkeletonTextured.MAX_COUNT_BONES too!
  MAX_COUNT_BONES = 32;

  SHADER_SmoothMSAA = 'SmoothMSAA';
  SHADER_SmoothByKernelMSAA = 'SmoothByKernelMSAA';
  SHADER_SmoothFXAA = 'SmoothFXAA2';
  SHADER_TextFromTexture = 'TextFromTexture';
  SHADER_TextureReplaceColor = 'TextureReplaceColor';
  SHADER_DoubleColor = 'DoubleColor';
  SHADER_SimpleTexture = 'SimpleTexture';
  SHADER_InstancingTexturedQuads = 'InstancingTexturedQuads';
  SHADER_SingleColor = 'SingleColor';
  SHADER_Fog = 'Fog';
  SHADER_ColoredVertexes = 'ColoredVertexes';
  SHADER_Layout = 'Layout';
  SHADER_StrokeCurve = 'StrokeCurve';
  SHADER_StrokeCurveMulticolored = 'StrokeCurveMulticolored';
  SHADER_SkeletonTextured = 'SkeletonTextured';

implementation

{ TShaderParametr }

function BuildBinaryOperator(a, b: TShaderParametr; Oper: AnsiString): TShaderParametr; inline;
begin
  Result.ParametrType := a.ParametrType;
  if (a.MicroProgramm <> '') then
    begin
    if (b.MicroProgramm <> '') then
      Result.MicroProgramm := '(' + a.MicroProgramm + Oper + b.MicroProgramm + ')' else
      Result.MicroProgramm := '(' + a.MicroProgramm + Oper + b.Name + ')';
    end else
  if (b.MicroProgramm <> '') then
    begin
    Result.MicroProgramm := '(' + a.Name + Oper + b.MicroProgramm + ')';
    end else
  Result.MicroProgramm := '(' + a.Name + Oper + b.Name + ')';
end;

class operator TShaderParametr.Add(a, b: TShaderParametr): TShaderParametr;
begin
  Result := BuildBinaryOperator(a, b, ' + ');
  //Result.Name := '(' + a.Name + 'Add' + b.Name + ')';
end;

class operator TShaderParametr.Divide(a, b: TShaderParametr): TShaderParametr;
begin
  Result := BuildBinaryOperator(a, b, ' / ');
end;

class operator TShaderParametr.Implicit(a: TShaderParametr): AnsiString;
begin
  if a.MicroProgramm <> '' then
    Result := a.MicroProgramm
  else
    Result := a.Name;
end;

class operator TShaderParametr.Multiply(a, b: TShaderParametr): TShaderParametr;
begin
  Result := BuildBinaryOperator(a, b, ' * ');
end;

class operator TShaderParametr.Subtract(a, b: TShaderParametr): TShaderParametr;
begin
  Result := BuildBinaryOperator(a, b, ' - ');
end;

end.
