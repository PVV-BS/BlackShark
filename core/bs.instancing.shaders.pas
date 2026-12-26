{
-- Begin License block --

  Copyright (C) 2019-2022 Pavlov V.V. (PVV)

  "Black Shark Graphics Engine" for Delphi and Lazarus (named
"Library" in the file "License(LGPL).txt" included in this distribution).
The Library is free software.

  Last revised December, 2026

  This file is part of "Black Shark Graphics Engine", and may only be
used, modified, and distributed under the terms of the project license
"License(LGPL).txt". By continuing to use, modify, or distribute this
file you indicate that you have read the license and understand and
accept it fully.

  "Black Shark Graphics Engine" is distributed in the hope that it will be
useful, but WITHOUT ANY WARRANTY; without even the implied
warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.

-- End License block --
}

unit bs.instancing.shaders;

{$I BlackSharkCfg.inc}

interface

uses
    bs.shader
  , bs.shader.intf
  , bs.instancing.intf
  ;

type
  TBlackSharkParticleShader = class(TBlackSharkShader, IBlackSharkParticleShader)
  private
    { input uniforms }
    FMVP: PShaderParametr;
    { input variables }
    FPosition: PShaderParametr;
    function GetMVP: PShaderParametr;
    function GetPosition: PShaderParametr;
  public
    constructor Create(const AName: string; const DataVertex, DataFragment: PAnsiChar; AMVPasUniform: Boolean); override;
    { input uniforms }
    property MVP: PShaderParametr read GetMVP;
    { input variables }
    property Position: PShaderParametr read GetPosition;
  end;

  TBlackSharkParticlePointShader = class(TBlackSharkParticleShader, IBlackSharkParticlePointShader)
  private
    { input variable }
    FColor: PShaderParametr;
    function GetColor: PShaderParametr;
  public
    constructor Create(const AName: string; const DataVertex, DataFragment: PAnsiChar; AMVPasUniform: Boolean); override;
    { input variable }
    property Color: PShaderParametr read GetColor;
  end;

  { TTexturedParticleShader }

  TTexturedParticleShader = class(TBlackSharkParticleShader, ITexturedParticleShader)
  private
    { input uniforms }
    FUV: PShaderParametr;
    FTexSampler: PShaderParametr;
    function GetTexSampler: PShaderParametr;
    function GetUV: PShaderParametr;
  public
    constructor Create(const AName: string; const DataVertex, DataFragment: PAnsiChar; AMVPasUniform: Boolean); override;
    { input uniforms }
    property UV: PShaderParametr read FUV;
    property TexSampler: PShaderParametr read FTexSampler;
  end;

  { TParticlesMultiUVShader }

  TParticlesMultiUVShader = class(TBlackSharkParticleShader, IParticlesMultiUVShader)
  private
    { input uniforms }
    FTexSampler: PShaderParametr;
    FUVPosition: PShaderParametr;
    function GetTexSampler: PShaderParametr;
    function GetUVPosition: PShaderParametr;
  public
    const
      VSH = 'uniform mat4 MVP;' + sLineBreak +
            '// input attributes' + sLineBreak +
            'attribute vec4 a_position;' + sLineBreak +
            'attribute vec2 a_uv_position;' + sLineBreak +
            '// out parameters' + sLineBreak +
            'varying vec2 v_texCoord;' + sLineBreak +

            'void main()' + sLineBreak +
            '{' + sLineBreak +
	            'gl_Position = MVP*vec4(a_position.xyz, 1.0);' + sLineBreak +
	            'v_texCoord = a_uv_position;' + sLineBreak +
            '}';

      FSH = 'precision mediump float;' + sLineBreak +
            '// uniforms' + sLineBreak +
            'uniform sampler2D s_texture;' + sLineBreak +
            '// input color variables' + sLineBreak +
            'varying vec2 v_texCoord;' + sLineBreak +

            'void main()' + sLineBreak +
            '{' + sLineBreak +
	            'gl_FragColor = texture2D( s_texture, v_texCoord );' + sLineBreak +
            '}';

  public
    constructor Create(const AName: string; const DataVertex, DataFragment: PAnsiChar; AMVPasUniform: Boolean); override;
    { input uniforms }
    property TexSampler: PShaderParametr read GetTexSampler;
    property UVPosition: PShaderParametr read GetUVPosition;
  end;

  { TParticlesMultiUVSingleColorShader }

  TParticlesMultiUVSingleColorShader = class(TParticlesMultiUVShader, IParticlesMultiUVSingleColorShader)
  private
    { input uniforms }
    FColor: PShaderParametr;
    function GetColor: PShaderParametr;
  public
    const
      FSH_Col = 'precision mediump float;' + sLineBreak +
            'uniform sampler2D s_texture;' + sLineBreak +
            'uniform vec3 color;' + sLineBreak +
            'varying vec2 v_texCoord;' + sLineBreak +

            'void main()' + sLineBreak +
            '{' + sLineBreak +
	            'vec4 col = texture2D( s_texture, v_texCoord );' + sLineBreak +
	            'gl_FragColor = vec4(color, col.a);' + sLineBreak +
            '}';

      FSH_COL_REP =
        'precision mediump float;' + sLineBreak +
        'uniform sampler2D s_texture;' + sLineBreak +
        'uniform vec3 color; //HLS ' + sLineBreak +
        'varying vec2 v_texCoord;' + sLineBreak +
        '//varying float v_opacity;' + sLineBreak +

        'const float HLSMAX = 0.9411764;' + sLineBreak +

        'float HueToRGB(float hue, float p, float q)' + sLineBreak +
        '{' + sLineBreak +
        '  float h;' + sLineBreak +
        '  if (hue < 0.0)' + sLineBreak +
        '    h = hue + HLSMAX; else' + sLineBreak +
        '  if (hue > HLSMAX)' + sLineBreak +
        '    h = hue - HLSMAX; else' + sLineBreak +
        '	   h = hue;' + sLineBreak +
        '  if (h < 0.166666*HLSMAX) // 1/6' + sLineBreak +
        '    return (p + ((q-p)*6.0*h*HLSMAX)); else' + sLineBreak +
        '  if (h < 0.5*HLSMAX)' + sLineBreak +
        '    return q; else' + sLineBreak +
        '  if (h < 0.666666*HLSMAX) // 2/3' + sLineBreak +
        '    return (p + ((q-p)*6.0*HLSMAX*(0.666666*HLSMAX-h)));' + sLineBreak +
        '  return p;' + sLineBreak +
        '}' + sLineBreak +

        'vec3 HLStoRGB(vec3 HLS)' + sLineBreak +
        '{' + sLineBreak +
        '  if (HLS.z == 0.0)' + sLineBreak +
        '  {' + sLineBreak +
        '    // gray scale' + sLineBreak +
        '    return vec3(HLS.y, HLS.y, HLS.y);' + sLineBreak +
        '  } else' + sLineBreak +
        '  {' + sLineBreak +
        '	   float p, q;' + sLineBreak +
        '    if (HLS.y > 0.5*HLSMAX)' + sLineBreak +
        '      q = (HLS.y + HLS.z - (HLS.y*HLS.z)*HLSMAX); else' + sLineBreak +
        '      q = (HLS.y * (HLSMAX + HLS.z));' + sLineBreak +
        '	   p = HLS.y*2.0 - q;' + sLineBreak +
        '    return vec3(HueToRGB(HLS.x+0.333333*HLSMAX, p, q), HueToRGB(HLS.x, p, q), HueToRGB(HLS.x-0.333333*HLSMAX, p, q));' + sLineBreak +
        '  }' + sLineBreak +
        '}' + sLineBreak +


        'void main()' + sLineBreak +
        '{' + sLineBreak +
        ' vec4 c_tex = texture2D( s_texture, v_texCoord );' + sLineBreak +
        '	float cMax = max( max(c_tex.r, c_tex.g), c_tex.b);' + sLineBreak +
        '	float cMin = min( min(c_tex.r, c_tex.g), c_tex.b);' + sLineBreak +
        '	gl_FragColor = vec4(HLStoRGB(vec3(color.x, (cMax+cMin)*0.5, color.z)), c_tex.a); //  * v_opacity' + sLineBreak +
        '}';
  public
    constructor Create(const AName: string; const DataVertex, DataFragment: PAnsiChar; AMVPasUniform: Boolean); override;
    { input uniforms }
    property Color: PShaderParametr read GetColor;
  end;

implementation


{ TBlackSharkParticleShader }

constructor TBlackSharkParticleShader.Create(const AName: string; const DataVertex, DataFragment: PAnsiChar; AMVPasUniform: Boolean);
begin
  inherited;
  FMVP := AddUniform('MVP', stMat4, tsVertex);
  FPosition := AddAttribute('a_position', stVec3, tsVertex);
end;

function TBlackSharkParticleShader.GetMVP: PShaderParametr;
begin
  Result := FMVP;
end;

function TBlackSharkParticleShader.GetPosition: PShaderParametr;
begin
  Result := FPosition;
end;

{ TBlackSharkParticlePointShader }

constructor TBlackSharkParticlePointShader.Create(const AName: string; const DataVertex, DataFragment: PAnsiChar; AMVPasUniform: Boolean);
begin
  inherited;
  FColor := AddAttribute('a_color', stVec3, tsVertex);
end;

function TBlackSharkParticlePointShader.GetColor: PShaderParametr;
begin
  Result := FColor;
end;

{ TTexturedParticleShader }

function TTexturedParticleShader.GetTexSampler: PShaderParametr;
begin
  Result := FTexSampler;
end;

function TTexturedParticleShader.GetUV: PShaderParametr;
begin
  Result := FUV;
end;

constructor TTexturedParticleShader.Create(const AName: string; const DataVertex, DataFragment: PAnsiChar; AMVPasUniform: Boolean);
begin
  inherited;
  FUV := AddUniform('uv', stVec2, tsVertex);
  FTexSampler := AddUniform('s_texture', stSampler2D, tsFragment);
end;

{ TParticlesMultiUVShader }

constructor TParticlesMultiUVShader.Create(const AName: string; const DataVertex, DataFragment: PAnsiChar; AMVPasUniform: Boolean);
begin
  inherited;
  FTexSampler := AddUniform('s_texture', stSampler2D, tsFragment);
  FUVPosition := AddAttribute('a_uv_position', stVec2, tsVertex);
end;

function TParticlesMultiUVShader.GetTexSampler: PShaderParametr;
begin
  Result := FTexSampler;
end;

function TParticlesMultiUVShader.GetUVPosition: PShaderParametr;
begin
  Result := FUVPosition;
end;

{ TParticlesMultiUVSingleColorShader }

constructor TParticlesMultiUVSingleColorShader.Create(const AName: string; const DataVertex, DataFragment: PAnsiChar; AMVPasUniform: Boolean);
begin
  inherited;
  FColor := AddUniform('color', stVec3, tsFragment);
end;

function TParticlesMultiUVSingleColorShader.GetColor: PShaderParametr;
begin
  Result := FColor;
end;

end.
